import SwiftUI
import ViaVeredaCore

@Observable
@MainActor
public final class PracticeSessionViewModel {
    enum State {
        case answering
        case showingResult(
            card: ConjugationCard,
            person: Person,
            subjectVariant: String,
            userAnswer: String,
            isCorrect: Bool
        )
        case completed
    }

    private let sessionCoordinator: SessionCoordinator
    private let cardPresenter: CardPresenter
    private let progressTracker: ProgressTracker
    private let practiceRepository: PracticeRepository
    private let statsRepository: StatsRepository
    private let statsCalculator: StatsCalculator

    private(set) var cards: [ConjugationCard] = []
    private(set) var state: State = .answering
    private(set) var correctCount: Int = 0

    private(set) var sessionState: SessionState?

    var currentIndex: Int {
        sessionState?.currentIndex ?? 0
    }

    var currentPerson: Person? {
        sessionState?.currentPerson
    }

    var currentSubjectVariant: String? {
        sessionState?.currentSubjectVariant
    }

    public init(
        sessionCoordinator: SessionCoordinator,
        cardPresenter: CardPresenter,
        progressTracker: ProgressTracker,
        practiceRepository: PracticeRepository,
        statsRepository: StatsRepository,
        statsCalculator: StatsCalculator
    ) {
        self.sessionCoordinator = sessionCoordinator
        self.cardPresenter = cardPresenter
        self.progressTracker = progressTracker
        self.practiceRepository = practiceRepository
        self.statsRepository = statsRepository
        self.statsCalculator = statsCalculator
    }

    var currentCard: ConjugationCard? {
        sessionState?.currentCard
    }

    var progress: Double {
        guard let sessionState = sessionState, !cards.isEmpty else { return 0 }
        switch sessionState.phase {
        case .initialPass:
            return Double(sessionState.currentIndex) / Double(cards.count)
        case .masteryLoop:
            return 1.0
        case .complete:
            return 1.0
        }
    }

    var isComplete: Bool {
        if case .completed = state { return true }
        return false
    }

    func loadSession(cards: [ConjugationCard]) async {
        self.cards = cards
        self.state = .answering
        self.correctCount = 0

        do {
            // Load practice records
            let practiceRecords = try await practiceRepository.getAllRecords()
            let recordsDict = Dictionary(uniqueKeysWithValues: practiceRecords.map { ($0.cardId, $0) })

            // Create session state
            self.sessionState = await sessionCoordinator.createSession(
                cards: cards,
                practiceRecords: recordsDict
            )
        } catch {
            print("Error loading session: \(error)")
        }
    }

    func submitAnswer(_ answer: String) async {
        guard let state = sessionState,
              let card = currentCard,
              let person = currentPerson,
              let subjectVariant = currentSubjectVariant else { return }

        let (newState, result) = await sessionCoordinator.submitAnswer(answer, to: state)
        self.sessionState = newState

        if result.isCorrect {
            correctCount += 1
        }

        self.state = .showingResult(
            card: card,
            person: person,
            subjectVariant: subjectVariant,
            userAnswer: answer,
            isCorrect: result.isCorrect
        )
    }

    func continueToNext() async {
        guard let state = sessionState else { return }

        let newState = await sessionCoordinator.advanceToNext(state)
        self.sessionState = newState

        // Check if session is complete
        if newState.phase == .complete {
            self.state = .completed

            // Save all records and update stats
            Task {
                await saveSessionResults(state: newState)
            }
        } else {
            self.state = .answering
        }
    }

    private func saveSessionResults(state: SessionState) async {
        do {
            // Save all updated practice records
            for record in state.cardRecords.values {
                try await practiceRepository.saveRecord(record)
            }

            // Load all cards from cache (preloaded at app launch via async actor)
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

            // Calculate tense mastery
            let tenseMastery = statsCalculator.calculateTenseMastery(
                practiceRecords: allRecords,
                cards: allCards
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

            // Find weak verbs
            let weakVerbs = statsCalculator.findWeakVerbs(
                practiceRecords: allRecords,
                cards: allCards,
                limit: 10
            )

            // Update and save stats
            currentStats.currentStreak = newStreak
            currentStats.lastPracticeDate = Date()
            currentStats.conjugationMastery = conjugationMastery
            currentStats.vocabMastery = vocabMastery
            currentStats.tenseMastery = Dictionary(uniqueKeysWithValues: tenseMastery.map { ($0.key.rawValue, $0.value) })
            currentStats.weakVerbIds = weakVerbs.map { $0.verbId } // Backward compatibility
            currentStats.weakVerbs = weakVerbs
            currentStats.lastUpdated = Date()

            try await statsRepository.saveStats(currentStats)
        } catch {
            print("Error saving session results: \(error)")
        }
    }
}
