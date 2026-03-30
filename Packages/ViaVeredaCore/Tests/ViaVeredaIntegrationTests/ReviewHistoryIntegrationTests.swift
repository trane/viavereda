import Testing
import Foundation
import SwiftData
@testable import ViaVeredaCore

@Suite("Review History Integration Tests")
struct ReviewHistoryIntegrationTests {

    // MARK: - Test Helpers

    func makeTestContainer() throws -> ModelContainer {
        let schema = Schema([
            PracticeStatEntity.self,
            ReviewHistoryEntryEntity.self
        ])
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [config])
    }

    func makeTestCard(id: String, infinitive: String, tense: Tense) -> ConjugationCard {
        ConjugationCard(
            id: id,
            verbId: infinitive,
            infinitive: infinitive,
            tense: tense,
            cefrLevel: .a1,
            isIrregular: false,
            isReflexive: false,
            sentenceTemplate: "Eu ____ test.",
            conjugations: [
                .eu: "form_eu",
                .voce_ele_ela: "form_voce",
                .nos: "form_nos",
                .voces_eles_elas: "form_voces"
            ]
        )
    }

    struct MockCardPresenter: CardPresenter {
        var selectedPerson: Person = .eu

        func selectPerson(
            for card: ConjugationCard,
            record: PracticeRecord,
            analytics: UserPracticeAnalytics
        ) async -> (person: Person, subjectVariant: String) {
            return (selectedPerson, selectedPerson.rawValue)
        }

        func formatQuestion(card: ConjugationCard, person: Person, subjectVariant: String) -> String {
            return card.questionText(for: person)
        }

        func validateAnswer(_ userAnswer: String, card: ConjugationCard, person: Person) -> Bool {
            return userAnswer == card.correctAnswer(for: person)
        }

        func getCorrectAnswer(card: ConjugationCard, person: Person) -> String {
            return card.correctAnswer(for: person)
        }
    }

    // MARK: - Review History Logging Tests

    @Test("Review history entry logged on correct answer")
    func testReviewHistoryLoggedOnCorrectAnswer() async throws {
        let container = try makeTestContainer()
        let analyticsContext = ModelContext(container)
        analyticsContext.autosaveEnabled = false
        let analyticsService = PracticeAnalyticsService(modelContext: analyticsContext, userId: "test")

        let reviewHistoryRepo = SwiftDataReviewHistoryRepository(modelContainer: container)

        let presenter = MockCardPresenter(selectedPerson: .eu)
        let progressTracker = DefaultProgressTracker()
        let coordinator = DefaultSessionCoordinator(
            cardPresenter: presenter,
            progressTracker: progressTracker,
            analyticsService: analyticsService,
            reviewHistoryRepository: reviewHistoryRepo
        )

        let cards = [
            makeTestCard(id: "card1", infinitive: "falar", tense: .presente)
        ]

        // Create session
        var state = await coordinator.createSession(cards: cards, practiceRecords: [:])

        // Submit correct answer
        (state, _) = await coordinator.submitAnswer("form_eu", to: state)

        // Verify review history entry was logged
        let entries = try await reviewHistoryRepo.fetchAll()
        #expect(entries.count == 1)
        #expect(entries[0].cardId == "card1")
        #expect(entries[0].personKey == "eu")
        #expect(entries[0].wasCorrect == true)
    }

    @Test("Review history entry logged on incorrect answer")
    func testReviewHistoryLoggedOnIncorrectAnswer() async throws {
        let container = try makeTestContainer()
        let analyticsContext = ModelContext(container)
        analyticsContext.autosaveEnabled = false
        let analyticsService = PracticeAnalyticsService(modelContext: analyticsContext, userId: "test")

        let reviewHistoryRepo = SwiftDataReviewHistoryRepository(modelContainer: container)

        let presenter = MockCardPresenter(selectedPerson: .eu)
        let progressTracker = DefaultProgressTracker()
        let coordinator = DefaultSessionCoordinator(
            cardPresenter: presenter,
            progressTracker: progressTracker,
            analyticsService: analyticsService,
            reviewHistoryRepository: reviewHistoryRepo
        )

        let cards = [
            makeTestCard(id: "card1", infinitive: "falar", tense: .presente)
        ]

        // Create session
        var state = await coordinator.createSession(cards: cards, practiceRecords: [:])

        // Submit incorrect answer
        (state, _) = await coordinator.submitAnswer("wrong", to: state)

        // Verify review history entry was logged
        let entries = try await reviewHistoryRepo.fetchAll()
        #expect(entries.count == 1)
        #expect(entries[0].cardId == "card1")
        #expect(entries[0].personKey == "eu")
        #expect(entries[0].wasCorrect == false)
    }

    @Test("Multiple answers logged in sequence")
    func testMultipleAnswersLogged() async throws {
        let container = try makeTestContainer()
        let analyticsContext = ModelContext(container)
        analyticsContext.autosaveEnabled = false
        let analyticsService = PracticeAnalyticsService(modelContext: analyticsContext, userId: "test")

        let reviewHistoryRepo = SwiftDataReviewHistoryRepository(modelContainer: container)

        let presenter = MockCardPresenter(selectedPerson: .eu)
        let progressTracker = DefaultProgressTracker()
        let coordinator = DefaultSessionCoordinator(
            cardPresenter: presenter,
            progressTracker: progressTracker,
            analyticsService: analyticsService,
            reviewHistoryRepository: reviewHistoryRepo
        )

        let cards = [
            makeTestCard(id: "card1", infinitive: "falar", tense: .presente),
            makeTestCard(id: "card2", infinitive: "comer", tense: .presente),
            makeTestCard(id: "card3", infinitive: "partir", tense: .presente)
        ]

        // Create session
        var state = await coordinator.createSession(cards: cards, practiceRecords: [:])

        // Submit answers
        (state, _) = await coordinator.submitAnswer("form_eu", to: state)
        state = await coordinator.advanceToNext(state)

        (state, _) = await coordinator.submitAnswer("wrong", to: state)
        state = await coordinator.advanceToNext(state)

        (state, _) = await coordinator.submitAnswer("form_eu", to: state)
        state = await coordinator.advanceToNext(state)

        // Verify all entries logged
        let entries = try await reviewHistoryRepo.fetchAll()
        #expect(entries.count == 3)

        // Newest first
        #expect(entries[0].cardId == "card3")
        #expect(entries[0].wasCorrect == true)

        #expect(entries[1].cardId == "card2")
        #expect(entries[1].wasCorrect == false)

        #expect(entries[2].cardId == "card1")
        #expect(entries[2].wasCorrect == true)
    }

    @Test("Mastery loop answers also logged")
    func testMasteryLoopAnswersLogged() async throws {
        let container = try makeTestContainer()
        let analyticsContext = ModelContext(container)
        analyticsContext.autosaveEnabled = false
        let analyticsService = PracticeAnalyticsService(modelContext: analyticsContext, userId: "test")

        let reviewHistoryRepo = SwiftDataReviewHistoryRepository(modelContainer: container)

        let presenter = MockCardPresenter(selectedPerson: .eu)
        let progressTracker = DefaultProgressTracker()
        let coordinator = DefaultSessionCoordinator(
            cardPresenter: presenter,
            progressTracker: progressTracker,
            analyticsService: analyticsService,
            reviewHistoryRepository: reviewHistoryRepo
        )

        let cards = [
            makeTestCard(id: "card1", infinitive: "falar", tense: .presente)
        ]

        // Create session
        var state = await coordinator.createSession(cards: cards, practiceRecords: [:])

        // First attempt - incorrect
        (state, _) = await coordinator.submitAnswer("wrong", to: state)
        state = await coordinator.advanceToNext(state)

        #expect(state.phase == .masteryLoop)

        // Mastery loop - correct
        (state, _) = await coordinator.submitAnswer("form_eu", to: state)

        // Verify both attempts logged
        let entries = try await reviewHistoryRepo.fetchAll()
        #expect(entries.count == 2)

        // Newest first
        #expect(entries[0].cardId == "card1")
        #expect(entries[0].wasCorrect == true)

        #expect(entries[1].cardId == "card1")
        #expect(entries[1].wasCorrect == false)
    }

    @Test("Review history includes timestamp and person")
    func testReviewHistoryIncludesTimestampAndPerson() async throws {
        let container = try makeTestContainer()
        let analyticsContext = ModelContext(container)
        analyticsContext.autosaveEnabled = false
        let analyticsService = PracticeAnalyticsService(modelContext: analyticsContext, userId: "test")

        let reviewHistoryRepo = SwiftDataReviewHistoryRepository(modelContainer: container)

        let presenter = MockCardPresenter(selectedPerson: .voce_ele_ela)
        let progressTracker = DefaultProgressTracker()
        let coordinator = DefaultSessionCoordinator(
            cardPresenter: presenter,
            progressTracker: progressTracker,
            analyticsService: analyticsService,
            reviewHistoryRepository: reviewHistoryRepo
        )

        let cards = [
            makeTestCard(id: "card1", infinitive: "falar", tense: .presente)
        ]

        // Create session
        var state = await coordinator.createSession(cards: cards, practiceRecords: [:])

        let beforeSubmit = Date()

        // Submit answer
        (state, _) = await coordinator.submitAnswer("form_voce", to: state)

        let afterSubmit = Date()

        // Verify entry has correct data
        let entries = try await reviewHistoryRepo.fetchAll()
        #expect(entries.count == 1)

        let entry = entries[0]
        #expect(entry.cardId == "card1")
        #expect(entry.personKey == "voce_ele_ela")
        #expect(entry.wasCorrect == true)
        #expect(entry.timestamp >= beforeSubmit)
        #expect(entry.timestamp <= afterSubmit)
    }
}
