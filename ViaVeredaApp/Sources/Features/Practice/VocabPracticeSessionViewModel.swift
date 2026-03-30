import SwiftUI
import ViaVeredaCore

@Observable
@MainActor
public final class VocabPracticeSessionViewModel {
    enum State: Equatable {
        case answering
        case showingResult(
            card: VocabCard,
            direction: VocabReviewDirection,
            userAnswer: String,
            isCorrect: Bool
        )
        case completed
        // Multi-context states
        case multiContextAnswering(
            card: VocabCard,
            direction: VocabReviewDirection,
            contextIndex: Int
        )
        case multiContextShowingResult(
            card: VocabCard,
            direction: VocabReviewDirection,
            contextIndex: Int,
            userAnswer: String,
            isCorrect: Bool
        )
        case multiContextComplete(
            card: VocabCard,
            direction: VocabReviewDirection,
            allCorrect: Bool
        )
    }

    private let sessionCoordinator: VocabSessionCoordinator
    private let answerValidator: VocabAnswerValidator
    private let practiceRepository: PracticeRepository
    private let statsRepository: StatsRepository
    private let statsCalculator: StatsCalculator
    private let speechService: SpeechSynthesisService

    private(set) var cards: [VocabCard] = []
    private(set) var state: State = .answering
    private(set) var correctCount: Int = 0

    private(set) var sessionState: VocabSessionState?

    /// Track first attempt results for completion stats (PT→EN phase only)
    private(set) var firstAttemptResults: [CardResult] = []

    // MARK: - Multi-Context State

    /// Contexts for the current card (derived from VocabMeaning)
    private(set) var currentContexts: [ContextMeaning] = []

    /// Completed contexts for the current card
    private(set) var completedContexts: [CompletedContext] = []

    /// Current user answer for multi-context mode
    private(set) var currentUserAnswer: String = ""

    /// The current direction based on session phase
    var currentDirection: VocabReviewDirection {
        guard let phase = sessionState?.phase else { return .ptToEn }
        switch phase {
        case .ptToEn, .masteryPtToEn:
            return .ptToEn
        case .enToPt, .masteryEnToPt:
            return .enToPt
        case .complete:
            return .ptToEn
        }
    }

    var currentCard: VocabCard? {
        sessionState?.currentCard
    }

    var progress: Double {
        guard let sessionState = sessionState, !cards.isEmpty else { return 0 }
        let totalCards = cards.count * 2 // PT→EN + EN→PT

        switch sessionState.phase {
        case .ptToEn:
            return Double(sessionState.currentIndex) / Double(totalCards)
        case .masteryPtToEn:
            return Double(cards.count) / Double(totalCards)
        case .enToPt:
            return Double(cards.count + sessionState.currentIndex) / Double(totalCards)
        case .masteryEnToPt, .complete:
            return 1.0
        }
    }

    var isComplete: Bool {
        if case .completed = state { return true }
        return false
    }

    /// Session state for completion view (adapts vocab state to SessionState format)
    var completionSessionState: SessionState? {
        guard let vocabState = sessionState, vocabState.phase == .complete else { return nil }

        // Create dummy ConjugationCards just for the count (SessionCompleteView only uses .count)
        let dummyCards: [ConjugationCard] = cards.map { vocabCard in
            ConjugationCard(
                id: vocabCard.id,
                verbId: vocabCard.id,
                infinitive: vocabCard.baseWord,
                tense: .presente,
                cefrLevel: vocabCard.cefrLevel,
                isIrregular: false,
                isReflexive: false,
                sentenceTemplate: "",
                conjugations: [:]
            )
        }

        return SessionState(
            cards: dummyCards,
            cardRecords: [:],
            phase: .complete,
            currentIndex: cards.count,
            currentPerson: .eu,
            currentSubjectVariant: "",
            firstAttemptResults: firstAttemptResults,
            incorrectCardIndices: []
        )
    }

    public init(
        sessionCoordinator: VocabSessionCoordinator,
        answerValidator: VocabAnswerValidator,
        practiceRepository: PracticeRepository,
        statsRepository: StatsRepository,
        statsCalculator: StatsCalculator,
        speechService: SpeechSynthesisService
    ) {
        self.sessionCoordinator = sessionCoordinator
        self.answerValidator = answerValidator
        self.practiceRepository = practiceRepository
        self.statsRepository = statsRepository
        self.statsCalculator = statsCalculator
        self.speechService = speechService
    }

    // MARK: - Speech Methods

    /// Whether speech is currently playing.
    var isSpeaking: Bool {
        speechService.isSpeaking
    }

    /// Speaks the given Portuguese text.
    func speak(_ text: String) {
        speechService.speak(text)
    }

    /// Speaks the current card's Portuguese word.
    func speakCurrentWord() {
        guard let card = currentCard else { return }
        speechService.speak(card.portuguese)
    }

    /// Stops any currently playing speech.
    func stopSpeaking() {
        speechService.stop()
    }

    func loadSession(cards: [VocabCard]) async {
        self.cards = cards
        self.correctCount = 0
        self.firstAttemptResults = []
        self.sessionState = sessionCoordinator.createSession(cards: cards)

        // Start multi-context flow for the first card
        if let card = currentCard {
            startMultiContextForCard(card)
        } else {
            self.state = .answering
        }
    }

    // MARK: - Multi-Context Helpers

    /// Converts VocabMeaning array to ContextMeaning array, deduplicating based on direction.
    ///
    /// For PT→EN direction:
    /// Uses `VocabMeaning.deduplicatedByTranslation()` to merge meanings with the same English translation,
    /// then selects a safe example (one that doesn't reveal the answer) for each merged context.
    ///
    /// Example: "ancorar" has meanings:
    /// - "fazer fundear" context → "to anchor"
    /// - "general" context → "to anchor"
    ///
    /// These are merged into one context with combined label: "fazer fundear / general" → "to anchor"
    ///
    /// For EN→PT direction:
    /// Creates a single context since all meanings translate to the same Portuguese word.
    /// The prompt combines all English meanings (e.g., "anatomy / language / geography").
    private func createContextMeanings(from card: VocabCard, direction: VocabReviewDirection) -> [ContextMeaning] {
        switch direction {
        case .ptToEn:
            // Use the deduplication utility from ViaVeredaCore
            let mergedMeanings = card.meanings.deduplicatedByTranslation()

            return mergedMeanings.map { merged in
                // Find a safe example from the merged examples
                let safeExample = merged.examples
                    .first { !exampleContainsAnswerVariant($0, baseWord: card.baseWord) }
                    ?? merged.examples.first
                    ?? ""

                return ContextMeaning(
                    context: merged.combinedContext,
                    translation: merged.translation,
                    example: safeExample,
                    cefrLevel: merged.cefrLevel
                )
            }

        case .enToPt:
            // For EN→PT, all meanings have the same Portuguese answer, so create ONE context.
            // Combine all English translations as the prompt text.
            let combinedEnglish = card.meanings
                .map(\.displayEnglish)
                .joined(separator: " / ")

            let combinedContexts = card.meanings
                .compactMap(\.context)
                .joined(separator: " / ")

            // Don't show examples for EN→PT (they're in Portuguese and would reveal the answer)
            return [
                ContextMeaning(
                    context: combinedContexts.isEmpty ? "general" : combinedContexts,
                    translation: combinedEnglish,
                    example: "",
                    cefrLevel: card.cefrLevel
                )
            ]
        }
    }

    /// Checks if an example sentence contains the answer word or any of its morphological variants.
    /// Catches plural forms, verb conjugations, and other common Portuguese variations.
    private func exampleContainsAnswerVariant(_ example: String, baseWord: String) -> Bool {
        let lowerExample = example.lowercased()
        let lowerBase = baseWord.lowercased()

        // Check exact match first
        if lowerExample.contains(lowerBase) { return true }

        // Generate common Portuguese morphological variants
        let variants = generatePortugueseVariants(lowerBase)
        for variant in variants {
            if lowerExample.contains(variant) { return true }
        }

        return false
    }

    /// Generates common Portuguese morphological variants of a word.
    /// Handles plurals, verb conjugations, and other common patterns.
    private func generatePortugueseVariants(_ word: String) -> [String] {
        var variants: [String] = []

        // Common plural patterns
        // -a → -as (rédea → rédeas)
        // -o → -os (carro → carros)
        // -e → -es (ponte → pontes)
        variants.append(word + "s")

        // -r → -res (flor → flores, mar → mares)
        if word.hasSuffix("r") {
            variants.append(word + "es")
        }

        // -z → -zes (luz → luzes, paz → pazes)
        if word.hasSuffix("z") {
            variants.append(word + "es")
        }

        // -m → -ns (homem → homens, viagem → viagens)
        if word.hasSuffix("m") {
            let stem = String(word.dropLast())
            variants.append(stem + "ns")
        }

        // -l → -is (animal → animais, papel → papéis)
        if word.hasSuffix("l") {
            let stem = String(word.dropLast())
            variants.append(stem + "is")
            variants.append(stem + "éis") // papel → papéis
        }

        // -ão → -ões/-ães/-ãos (coração → corações, pão → pães, mão → mãos)
        if word.hasSuffix("ão") {
            let stem = String(word.dropLast(2))
            variants.append(stem + "ões")
            variants.append(stem + "ães")
            variants.append(stem + "ãos")
        }

        // Common verb conjugation patterns (infinitive → conjugated forms)
        // -ar verbs
        if word.hasSuffix("ar") {
            let stem = String(word.dropLast(2))
            variants.append(contentsOf: [
                stem + "o", stem + "a", stem + "as",
                stem + "amos", stem + "am",
                stem + "ei", stem + "ou", stem + "aram",
                stem + "ava", stem + "avam",
                stem + "ando"
            ])
        }

        // -er verbs
        if word.hasSuffix("er") {
            let stem = String(word.dropLast(2))
            variants.append(contentsOf: [
                stem + "o", stem + "e", stem + "es",
                stem + "emos", stem + "em",
                stem + "i", stem + "eu", stem + "eram",
                stem + "ia", stem + "iam",
                stem + "endo"
            ])
        }

        // -ir verbs
        if word.hasSuffix("ir") {
            let stem = String(word.dropLast(2))
            variants.append(contentsOf: [
                stem + "o", stem + "e", stem + "es",
                stem + "imos", stem + "em",
                stem + "i", stem + "iu", stem + "iram",
                stem + "ia", stem + "iam",
                stem + "indo"
            ])
        }

        return variants
    }

    /// Starts multi-context flow for a card
    private func startMultiContextForCard(_ card: VocabCard) {
        let direction = currentDirection
        currentContexts = createContextMeanings(from: card, direction: direction)
        completedContexts = []
        currentUserAnswer = ""

        // Always use multi-context flow for unified UI consistency
        state = .multiContextAnswering(card: card, direction: direction, contextIndex: 0)
    }

    /// Gets the MultiContextState for the view
    var multiContextState: MultiContextState {
        switch state {
        case .multiContextAnswering(_, _, let contextIndex):
            return .typing(contextIndex: contextIndex)
        case .multiContextShowingResult(_, _, let contextIndex, _, let isCorrect):
            return .showingResult(contextIndex: contextIndex, isCorrect: isCorrect)
        case .multiContextComplete(_, _, let allCorrect):
            return .complete(allCorrect: allCorrect)
        default:
            return .typing(contextIndex: 0)
        }
    }

    /// Whether currently in multi-context mode
    var isMultiContextMode: Bool {
        switch state {
        case .multiContextAnswering, .multiContextShowingResult, .multiContextComplete:
            return true
        default:
            // Check if current card has multiple meanings
            if let card = currentCard {
                return card.meanings.count > 1
            }
            return false
        }
    }

    func submitAnswer(_ answer: String) async {
        guard let sessionState = sessionState,
              let card = currentCard else { return }

        let direction = currentDirection
        let phase = sessionState.phase

        // Handle multi-context mode
        if case .multiContextAnswering(_, _, let contextIndex) = self.state {
            await submitMultiContextAnswer(answer, card: card, contextIndex: contextIndex)
            return
        }

        // Legacy single-context handling
        // Validate the answer
        let isCorrect: Bool
        let correctAnswer: String
        switch direction {
        case .ptToEn:
            isCorrect = answerValidator.validatePtToEnAnswer(card: card, answer: answer)
            // Use displayEnglish to strip parenthetical context for display
            correctAnswer = card.meanings.first?.displayEnglish ?? ""
        case .enToPt:
            isCorrect = answerValidator.validateEnToPtAnswer(card: card, answer: answer)
            correctAnswer = card.portuguese
        }

        // Track first attempt results (both PT→EN and EN→PT first passes, not mastery loops)
        if phase == .ptToEn || phase == .enToPt {
            let result = CardResult(
                cardId: card.id,
                cardIndex: sessionState.currentIndex,
                person: .eu, // Not applicable for vocab, use placeholder
                subjectVariant: direction.rawValue,
                userAnswer: answer,
                correctAnswer: correctAnswer,
                isCorrect: isCorrect,
                isFirstAttempt: true,
                timestamp: Date()
            )
            firstAttemptResults.append(result)
        }

        // Update session state
        let (newState, _) = sessionCoordinator.submitAnswer(
            state: sessionState,
            answer: answer,
            isCorrect: isCorrect
        )
        self.sessionState = newState

        if isCorrect {
            correctCount += 1
        }

        self.state = .showingResult(
            card: card,
            direction: direction,
            userAnswer: answer,
            isCorrect: isCorrect
        )

        // Auto-speak Portuguese after answer reveal
        switch direction {
        case .ptToEn:
            // Speak the Portuguese word that was shown
            speechService.speak(card.portuguese)
        case .enToPt:
            // Speak the correct Portuguese answer
            speechService.speak(card.portuguese)
        }
    }

    /// Handles answer submission in multi-context mode
    private func submitMultiContextAnswer(_ answer: String, card: VocabCard, contextIndex: Int) async {
        guard contextIndex < currentContexts.count else { return }

        let context = currentContexts[contextIndex]
        let direction = currentDirection

        // Validate the answer for this specific context
        let isCorrect: Bool
        let correctAnswer: String

        switch direction {
        case .ptToEn:
            // For PT→EN, check if answer matches any synonym in the translation
            // (synonyms are separated by " / ", e.g., "free-throw lane / paint")
            isCorrect = answerValidator.matchesAnySynonym(answer: answer, translation: context.translation)
            correctAnswer = context.translation
        case .enToPt:
            // For EN→PT, the answer should be the Portuguese word
            isCorrect = answerValidator.validateEnToPtAnswer(card: card, answer: answer)
            correctAnswer = card.portuguese
        }

        // Store user answer for display
        currentUserAnswer = answer

        // Add to completed contexts
        let completed = CompletedContext(
            id: "\(contextIndex)",
            context: context.context,
            userAnswer: answer,
            correctAnswer: correctAnswer,
            isCorrect: isCorrect,
            cefrLevel: context.cefrLevel
        )
        completedContexts.append(completed)

        if isCorrect {
            correctCount += 1
        }

        // Transition to showing result
        self.state = .multiContextShowingResult(
            card: card,
            direction: direction,
            contextIndex: contextIndex,
            userAnswer: answer,
            isCorrect: isCorrect
        )

        // Auto-speak Portuguese after answer reveal
        switch direction {
        case .ptToEn:
            // Speak the Portuguese word that was shown
            speechService.speak(card.portuguese)
        case .enToPt:
            // Speak the correct Portuguese answer
            speechService.speak(card.portuguese)
        }
    }

    func continueToNext() async {
        guard let sessionState = sessionState else { return }

        // Handle multi-context continuation
        switch self.state {
        case .multiContextShowingResult(let card, let direction, let contextIndex, _, _):
            await continueMultiContext(card: card, direction: direction, contextIndex: contextIndex)
            return

        case .multiContextComplete(let card, _, _):
            // Record first attempt results for the completed card
            await recordMultiContextResults(for: card)

            // Move to next card in session
            let newState = sessionCoordinator.advanceToNext(state: sessionState)
            self.sessionState = newState

            if newState.phase == .complete {
                self.state = .completed
                Task {
                    await saveSessionResults()
                }
            } else if let nextCard = newState.currentCard {
                startMultiContextForCard(nextCard)
            } else {
                self.state = .answering
            }
            return

        default:
            break
        }

        // Legacy single-context continuation
        let newState = sessionCoordinator.advanceToNext(state: sessionState)
        self.sessionState = newState

        // Check if session is complete
        if newState.phase == .complete {
            self.state = .completed

            // Save all records and update stats
            Task {
                await saveSessionResults()
            }
        } else if let card = newState.currentCard {
            // Start multi-context for next card
            startMultiContextForCard(card)
        } else {
            self.state = .answering
        }
    }

    /// Continues to the next context or completes the card
    private func continueMultiContext(card: VocabCard, direction: VocabReviewDirection, contextIndex: Int) async {
        let nextIndex = contextIndex + 1

        if nextIndex < currentContexts.count {
            // More contexts to test
            currentUserAnswer = ""
            self.state = .multiContextAnswering(card: card, direction: direction, contextIndex: nextIndex)
        } else {
            // All contexts completed - record results and advance to next card
            await recordMultiContextResults(for: card)

            guard let sessionState = sessionState else { return }

            // Move to next card in session
            let newState = sessionCoordinator.advanceToNext(state: sessionState)
            self.sessionState = newState

            if newState.phase == .complete {
                self.state = .completed
                Task {
                    await saveSessionResults()
                }
            } else if let nextCard = newState.currentCard {
                startMultiContextForCard(nextCard)
            } else {
                self.state = .multiContextAnswering(card: card, direction: direction, contextIndex: 0)
            }
        }
    }

    /// Records first attempt results for multi-context card
    private func recordMultiContextResults(for card: VocabCard) async {
        guard let sessionState = sessionState else { return }

        let direction = currentDirection
        let phase = sessionState.phase

        // Track first attempt results (PT→EN and EN→PT first passes, not mastery loops)
        if phase == .ptToEn || phase == .enToPt {
            for completed in completedContexts {
                let result = CardResult(
                    cardId: card.id,
                    cardIndex: sessionState.currentIndex,
                    person: .eu,
                    subjectVariant: "\(direction.rawValue)-\(completed.context)",
                    userAnswer: completed.userAnswer,
                    correctAnswer: completed.correctAnswer,
                    isCorrect: completed.isCorrect,
                    isFirstAttempt: true,
                    timestamp: Date()
                )
                firstAttemptResults.append(result)
            }
        }

        // Update session coordinator with overall result (card passes if all contexts correct)
        let allCorrect = completedContexts.allSatisfy(\.isCorrect)
        let (newState, _) = sessionCoordinator.submitAnswer(
            state: sessionState,
            answer: "",
            isCorrect: allCorrect
        )
        self.sessionState = newState
    }

    private func saveSessionResults() async {
        do {
            // Update practice records for each vocab card
            for card in cards {
                var record = try await practiceRepository.getRecord(for: card.id)
                    ?? PracticeRecord(cardId: card.id, cardType: .vocabulary)

                // Update the record based on session performance
                // For simplicity, mark as practiced with next due date
                record.repetitions += 1
                record.lastPracticedDate = Date()
                record.nextDueDate = Date().addingTimeInterval(86400) // 1 day

                try await practiceRepository.saveRecord(record)
            }

            // Load all cards and records for stats calculation
            let allCards = await AppDataCache.shared.getCards()
            let allVocabCards = await AppDataCache.shared.getVocabCards()
            let allRecords = try await practiceRepository.getAllRecords()

            // Calculate new streak
            var currentStats = try await statsRepository.getStats() ?? CachedStats()
            let newStreak = statsCalculator.calculateStreak(
                currentStreak: currentStats.currentStreak,
                lastPracticeDate: currentStats.lastPracticeDate,
                sessionCompletedDate: Date()
            )

            // Calculate per-type mastery
            let conjugationMastery = statsCalculator.calculateConjugationMastery(
                practiceRecords: allRecords,
                cards: allCards
            )
            let vocabMastery = statsCalculator.calculateVocabMastery(
                practiceRecords: allRecords,
                vocabCards: allVocabCards
            )

            // Update and save stats
            currentStats.currentStreak = newStreak
            currentStats.lastPracticeDate = Date()
            currentStats.conjugationMastery = conjugationMastery
            currentStats.vocabMastery = vocabMastery
            currentStats.lastUpdated = Date()

            try await statsRepository.saveStats(currentStats)
        } catch {
            print("Error saving vocab session results: \(error)")
        }
    }
}
