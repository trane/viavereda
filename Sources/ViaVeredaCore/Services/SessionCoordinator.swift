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
        incorrectCardIndices: Set<Int> = []
    ) {
        self.cards = cards
        self.cardRecords = cardRecords
        self.phase = phase
        self.currentIndex = currentIndex
        self.currentPerson = currentPerson
        self.currentSubjectVariant = currentSubjectVariant
        self.firstAttemptResults = firstAttemptResults
        self.incorrectCardIndices = incorrectCardIndices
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
                      practiceRecords: [String: PracticeRecord]) -> SessionState
    func submitAnswer(_ answer: String, to state: SessionState)
        -> (newState: SessionState, result: AnswerResult)
    func advanceToNext(_ state: SessionState) -> SessionState
}

public struct DefaultSessionCoordinator: SessionCoordinator, Sendable {
    private let cardPresenter: CardPresenter
    private let progressTracker: ProgressTracker

    public init(
        cardPresenter: CardPresenter = DefaultCardPresenter(),
        progressTracker: ProgressTracker = DefaultProgressTracker()
    ) {
        self.cardPresenter = cardPresenter
        self.progressTracker = progressTracker
    }

    public func createSession(
        cards: [ConjugationCard],
        practiceRecords: [String: PracticeRecord]
    ) -> SessionState {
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
            let record = state.cardRecords[firstCard.id] ?? PracticeRecord(
                cardId: firstCard.id,
                cardType: .conjugation,
                isIrregular: firstCard.isIrregular
            )
            let selection = cardPresenter.selectPerson(for: firstCard, record: record)
            state.currentPerson = selection.person
            state.currentSubjectVariant = selection.subjectVariant
        }

        return state
    }

    public func submitAnswer(
        _ answer: String,
        to state: SessionState
    ) -> (newState: SessionState, result: AnswerResult) {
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
        record = progressTracker.updatePersonMistakes(record, person: person, wasIncorrect: !isCorrect)

        // Update cardRecords
        var updatedRecords = state.cardRecords
        updatedRecords[currentCard.id] = record
        newState.cardRecords = updatedRecords

        return (newState, AnswerResult(
            isCorrect: isCorrect,
            correctAnswer: correctAnswer,
            cardResult: cardResult
        ))
    }

    public func advanceToNext(_ state: SessionState) -> SessionState {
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
            let record = newState.cardRecords[nextCard.id] ?? PracticeRecord(
                cardId: nextCard.id,
                cardType: .conjugation,
                isIrregular: nextCard.isIrregular
            )
            let selection = cardPresenter.selectPerson(for: nextCard, record: record)
            newState.currentPerson = selection.person
            newState.currentSubjectVariant = selection.subjectVariant
        } else {
            newState.currentPerson = nil
            newState.currentSubjectVariant = nil
        }

        return newState
    }
}
