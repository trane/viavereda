import Foundation

public struct SessionState: Sendable, Equatable {
    public let cards: [ConjugationCard]
    public var cardRecords: [String: PracticeRecord]
    public var phase: SessionPhase
    public var currentIndex: Int
    public var currentPerson: Person?
    public var currentSubjectVariant: String?
    public var firstAttemptResults: [CardResult]       // SM-2 updates from here
    public var incorrectCardIndices: Set<Int>          // Cards needing mastery
    public var cardPersonMap: [String: (person: Person, variant: String)]  // In-session cache

    public enum SessionPhase: Sendable, Equatable {
        case initialPass
        case masteryLoop
        case complete
    }

    public var effectiveCards: [ConjugationCard] {
        switch phase {
        case .initialPass: return cards
        case .masteryLoop: return incorrectCardIndices.sorted().map { cards[$0] }
        case .complete: return []
        }
    }

    public var currentCard: ConjugationCard? {
        let effective = effectiveCards
        guard currentIndex < effective.count else { return nil }
        return effective[currentIndex]
    }

    public init(
        cards: [ConjugationCard],
        cardRecords: [String: PracticeRecord],
        phase: SessionPhase = .initialPass,
        currentIndex: Int = 0,
        currentPerson: Person? = nil,
        currentSubjectVariant: String? = nil,
        firstAttemptResults: [CardResult] = [],
        incorrectCardIndices: Set<Int> = [],
        cardPersonMap: [String: (person: Person, variant: String)] = [:]
    ) {
        self.cards = cards
        self.cardRecords = cardRecords
        self.phase = phase
        self.currentIndex = currentIndex
        self.currentPerson = currentPerson
        self.currentSubjectVariant = currentSubjectVariant
        self.firstAttemptResults = firstAttemptResults
        self.incorrectCardIndices = incorrectCardIndices
        self.cardPersonMap = cardPersonMap
    }
    
    // Custom Equatable implementation to handle tuple comparison
    public static func == (lhs: SessionState, rhs: SessionState) -> Bool {
        guard lhs.cards == rhs.cards,
              lhs.cardRecords == rhs.cardRecords,
              lhs.phase == rhs.phase,
              lhs.currentIndex == rhs.currentIndex,
              lhs.currentPerson == rhs.currentPerson,
              lhs.currentSubjectVariant == rhs.currentSubjectVariant,
              lhs.firstAttemptResults == rhs.firstAttemptResults,
              lhs.incorrectCardIndices == rhs.incorrectCardIndices,
              lhs.cardPersonMap.count == rhs.cardPersonMap.count else {
            return false
        }
        
        // Compare cardPersonMap manually since tuples don't auto-conform to Equatable
        for (key, lhsValue) in lhs.cardPersonMap {
            guard let rhsValue = rhs.cardPersonMap[key],
                  lhsValue.person == rhsValue.person,
                  lhsValue.variant == rhsValue.variant else {
                return false
            }
        }
        
        return true
    }
}

public struct AnswerResult: Sendable, Equatable {
    public let isCorrect: Bool
    public let correctAnswer: String
    public let cardResult: CardResult

    public init(isCorrect: Bool, correctAnswer: String, cardResult: CardResult) {
        self.isCorrect = isCorrect
        self.correctAnswer = correctAnswer
        self.cardResult = cardResult
    }
}

public protocol SessionCoordinator: Sendable {
    func createSession(cards: [ConjugationCard],
                      practiceRecords: [String: PracticeRecord]) async -> SessionState
    func submitAnswer(_ answer: String, to state: SessionState)
        async -> (newState: SessionState, result: AnswerResult)
    func advanceToNext(_ state: SessionState) async -> SessionState
}

public struct DefaultSessionCoordinator: SessionCoordinator, Sendable {
    private let cardPresenter: CardPresenter
    private let progressTracker: ProgressTracker
    private let analyticsService: PracticeAnalyticsService
    private let reviewHistoryRepository: ReviewHistoryRepository

    public init(
        cardPresenter: CardPresenter = DefaultCardPresenter(),
        progressTracker: ProgressTracker = DefaultProgressTracker(),
        analyticsService: PracticeAnalyticsService,
        reviewHistoryRepository: ReviewHistoryRepository
    ) {
        self.cardPresenter = cardPresenter
        self.progressTracker = progressTracker
        self.analyticsService = analyticsService
        self.reviewHistoryRepository = reviewHistoryRepository
    }
    
    private func selectPersonForCard(
        _ card: ConjugationCard,
        state: SessionState
    ) async -> (Person, String) {
        let record = state.cardRecords[card.id]
        
        // 1. Check session cache first (for current session)
        if let cached = state.cardPersonMap[card.id] {
            return cached
        }
        
        // 2. Check persisted person (mastery mode)
        if let personStr = record?.lastReviewedPerson,
           let person = Person(rawValue: personStr),
           let variant = record?.lastReviewedSubjectVariant {
            return (person, variant)
        }
        
        // 3. Analytics-weighted selection
        let analytics = await analyticsService.getAnalytics()
        let fallbackRecord = record ?? PracticeRecord(
            cardId: card.id,
            cardType: .conjugation,
            isIrregular: card.isIrregular
        )
        return await cardPresenter.selectPerson(for: card, record: fallbackRecord, analytics: analytics)
    }

    public func createSession(
        cards: [ConjugationCard],
        practiceRecords: [String: PracticeRecord]
    ) async -> SessionState {
        var state = SessionState(
            cards: cards,
            cardRecords: practiceRecords,
            phase: .initialPass,
            currentIndex: 0,
            firstAttemptResults: [],
            incorrectCardIndices: []
        )

        // Select person for the first card
        if let firstCard = state.currentCard {
            let (person, variant) = await selectPersonForCard(firstCard, state: state)
            state.currentPerson = person
            state.currentSubjectVariant = variant
            // Cache the selection
            state.cardPersonMap[firstCard.id] = (person, variant)
        }

        return state
    }

    public func submitAnswer(
        _ answer: String,
        to state: SessionState
    ) async -> (newState: SessionState, result: AnswerResult) {
        guard let currentCard = state.currentCard,
              let person = state.currentPerson,
              let subjectVariant = state.currentSubjectVariant else {
            fatalError("submitAnswer called with no current card or person")
        }

        // Get practice record
        var record = state.cardRecords[currentCard.id] ?? PracticeRecord(
            cardId: currentCard.id,
            cardType: .conjugation,
            isIrregular: currentCard.isIrregular
        )

        // Validate answer
        let isCorrect = cardPresenter.validateAnswer(
            answer,
            card: currentCard,
            person: person
        )
        let correctAnswer = cardPresenter.getCorrectAnswer(
            card: currentCard,
            person: person
        )

        // Create result
        let isFirstAttempt = state.phase == .initialPass

        // Find the original card index in the full cards array
        let cardIndex: Int
        if state.phase == .initialPass {
            cardIndex = state.currentIndex
        } else {
            // In mastery loop, find the original index from sorted incorrect indices
            let sortedIncorrectIndices = state.incorrectCardIndices.sorted()
            cardIndex = sortedIncorrectIndices[state.currentIndex]
        }

        let cardResult = CardResult(
            cardId: currentCard.id,
            cardIndex: cardIndex,
            person: person,
            subjectVariant: subjectVariant,
            userAnswer: answer,
            correctAnswer: correctAnswer,
            isCorrect: isCorrect,
            isFirstAttempt: isFirstAttempt,
            timestamp: Date()
        )

        // Update state
        var newState = state

        // Track first attempt results
        if isFirstAttempt {
            newState.firstAttemptResults.append(cardResult)
            
            // Record analytics on FIRST attempt only
            let verbEnding = VerbEnding.from(infinitive: currentCard.infinitive)
            await analyticsService.recordAttempt(
                person: person,
                tense: currentCard.tense,
                verbEnding: verbEnding,
                isCorrect: isCorrect
            )
        }

        // Track incorrect cards
        if !isCorrect {
            newState.incorrectCardIndices.insert(cardIndex)
        } else if state.phase == .masteryLoop {
            // Remove from incorrect set if corrected in mastery loop
            newState.incorrectCardIndices.remove(cardIndex)
        }

        // Update record
        record = progressTracker.updateRecord(record, cardResult: cardResult, card: currentCard)
        
        // Persist person + cache on incorrect first attempt
        if !isCorrect && isFirstAttempt {
            record.lastReviewedPerson = person.rawValue
            record.lastReviewedSubjectVariant = subjectVariant
            newState.cardPersonMap[currentCard.id] = (person, subjectVariant)
        }
        
        // Clear person + cache on correct answer
        if isCorrect {
            record.lastReviewedPerson = nil
            record.lastReviewedSubjectVariant = nil
            newState.cardPersonMap.removeValue(forKey: currentCard.id)
        }

        // Update cardRecords
        var updatedRecords = state.cardRecords
        updatedRecords[currentCard.id] = record
        newState.cardRecords = updatedRecords

        // Log review history entry
        let historyEntry = ReviewHistoryEntry(
            timestamp: cardResult.timestamp,
            cardId: currentCard.id,
            personKey: person.rawValue,
            wasCorrect: isCorrect
        )
        try? await reviewHistoryRepository.save(entry: historyEntry)

        return (newState, AnswerResult(
            isCorrect: isCorrect,
            correctAnswer: correctAnswer,
            cardResult: cardResult
        ))
    }

    public func advanceToNext(_ state: SessionState) async -> SessionState {
        var newState = state
        newState.currentIndex += 1

        switch state.phase {
        case .initialPass:
            if newState.currentIndex >= state.cards.count {
                if state.incorrectCardIndices.isEmpty {
                    newState.phase = .complete
                } else {
                    newState.phase = .masteryLoop
                    newState.currentIndex = 0
                }
            }

        case .masteryLoop:
            let effectiveCount = state.incorrectCardIndices.count
            if newState.currentIndex >= effectiveCount {
                if state.incorrectCardIndices.isEmpty {
                    newState.phase = .complete
                } else {
                    newState.currentIndex = 0  // Loop again
                }
            }

        case .complete:
            break
        }

        // Select person for the next card
        if let nextCard = newState.currentCard {
            let (person, variant) = await selectPersonForCard(nextCard, state: newState)
            newState.currentPerson = person
            newState.currentSubjectVariant = variant
            // Cache the selection
            newState.cardPersonMap[nextCard.id] = (person, variant)
        } else {
            newState.currentPerson = nil
            newState.currentSubjectVariant = nil
        }

        return newState
    }
}
