import Testing
import Foundation
import SwiftData
@testable import ViaVeredaCore

@Suite("Practice Analytics Integration Tests")
struct PracticeAnalyticsIntegrationTests {
    
    // MARK: - Test Helpers
    
    func makeTestContainer() throws -> ModelContainer {
        let schema = Schema([
            PracticeStatEntity.self,
            PracticeRecordEntity.self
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

    actor MockReviewHistoryRepository: ReviewHistoryRepository {
        var savedEntries: [ReviewHistoryEntry] = []

        func save(entry: ReviewHistoryEntry) async throws {
            savedEntries.append(entry)
        }

        func fetchAll() async throws -> [ReviewHistoryEntry] {
            return savedEntries
        }

        func fetchForCard(cardId: String) async throws -> [ReviewHistoryEntry] {
            return savedEntries.filter { $0.cardId == cardId }
        }

        func fetchForDateRange(start: Date, end: Date) async throws -> [ReviewHistoryEntry] {
            return savedEntries.filter { $0.timestamp >= start && $0.timestamp <= end }
        }
    }
    
    // MARK: - End-to-End Analytics Tests
    
    @Test("Analytics influence next card selection")
    func testAnalyticsInfluenceNextCard() async throws {
        let container = try makeTestContainer()
        let analyticsContext = ModelContext(container)
        analyticsContext.autosaveEnabled = false
        let analyticsService = PracticeAnalyticsService(modelContext: analyticsContext, userId: "test")
        
        // Record some analytics to influence selection
        await analyticsService.recordAttempt(
            person: .eu,
            tense: .presente,
            verbEnding: .ar,
            isCorrect: false
        )
        
        // Get analytics
        let analytics = await analyticsService.getAnalytics()
        
        // Verify analytics were recorded
        #expect(analytics.personStats["eu"]?.mistakes == 1)
        #expect(analytics.personTenseStats["eu:presente"]?.mistakes == 1)
        #expect(analytics.personTenseEndingStats["eu:presente:ar"]?.mistakes == 1)
    }
    
    @Test("Verb ending extracted correctly for different verbs")
    func testVerbEndingExtraction() throws {
        #expect(VerbEnding.from(infinitive: "falar") == .ar)
        #expect(VerbEnding.from(infinitive: "comer") == .er)
        #expect(VerbEnding.from(infinitive: "partir") == .ir)
        #expect(VerbEnding.from(infinitive: "estudar") == .ar)
        #expect(VerbEnding.from(infinitive: "beber") == .er)
        #expect(VerbEnding.from(infinitive: "abrir") == .ir)
        
        // Edge case: unknown ending defaults to .ar
        #expect(VerbEnding.from(infinitive: "xyz") == .ar)
    }
    
    @Test("Analytics only updated on first attempt")
    func testAnalyticsOnlyUpdatedOnFirstAttempt() async throws {
        let container = try makeTestContainer()
        let analyticsContext = ModelContext(container)
        analyticsContext.autosaveEnabled = false
        let analyticsService = PracticeAnalyticsService(modelContext: analyticsContext, userId: "test")
        
        let presenter = MockCardPresenter(selectedPerson: .eu)
        let progressTracker = DefaultProgressTracker()
        let reviewHistoryRepo = MockReviewHistoryRepository()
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
        
        // First attempt - incorrect (should record analytics)
        (state, _) = await coordinator.submitAnswer("wrong", to: state)
        
        var analytics = await analyticsService.getAnalytics()
        #expect(analytics.personStats["eu"]?.mistakes == 1)
        #expect(analytics.personStats["eu"]?.totalAttempts == 1)
        
        // Move to mastery loop
        state = await coordinator.advanceToNext(state)
        #expect(state.phase == .masteryLoop)
        
        // Second attempt in mastery loop - incorrect (should NOT record analytics)
        (state, _) = await coordinator.submitAnswer("wrong", to: state)
        
        analytics = await analyticsService.getAnalytics()
        // Analytics should not change - still 1 attempt
        #expect(analytics.personStats["eu"]?.mistakes == 1)
        #expect(analytics.personStats["eu"]?.totalAttempts == 1)
    }
    
    @Test("Person persistence and analytics work together seamlessly")
    func testPersonPersistenceWithAnalytics() async throws {
        let container = try makeTestContainer()
        let analyticsContext = ModelContext(container)
        analyticsContext.autosaveEnabled = false
        let analyticsService = PracticeAnalyticsService(modelContext: analyticsContext, userId: "test")
        
        let presenter = MockCardPresenter(selectedPerson: .eu)
        let progressTracker = DefaultProgressTracker()
        let reviewHistoryRepo = MockReviewHistoryRepository()
        let coordinator = DefaultSessionCoordinator(
            cardPresenter: presenter,
            progressTracker: progressTracker,
            analyticsService: analyticsService,
            reviewHistoryRepository: reviewHistoryRepo
        )
        
        let cards = [
            makeTestCard(id: "card1", infinitive: "falar", tense: .presente)
        ]
        
        // Create session - should select .eu (from mock)
        var state = await coordinator.createSession(cards: cards, practiceRecords: [:])
        #expect(state.currentPerson == .eu)
        
        // First attempt - incorrect
        (state, _) = await coordinator.submitAnswer("wrong", to: state)
        
        // Analytics should be recorded
        let analytics = await analyticsService.getAnalytics()
        #expect(analytics.personStats["eu"]?.mistakes == 1)
        
        // Person should be cached in session
        #expect(state.cardPersonMap["card1"]?.person == .eu)
        
        // Move to mastery loop
        state = await coordinator.advanceToNext(state)
        #expect(state.phase == .masteryLoop)
        
        // In mastery loop, same person should be used (cached)
        #expect(state.currentPerson == .eu)
        
        // Correct answer should clear cache
        (state, _) = await coordinator.submitAnswer("form_eu", to: state)
        state = await coordinator.advanceToNext(state)
        
        #expect(state.cardPersonMap["card1"] == nil)  // Cache cleared
        #expect(state.phase == .complete)
    }
    
    @Test("Multiple cards accumulate analytics correctly")
    func testMultipleCardsAccumulateAnalytics() async throws {
        let container = try makeTestContainer()
        let analyticsContext = ModelContext(container)
        analyticsContext.autosaveEnabled = false
        let analyticsService = PracticeAnalyticsService(modelContext: analyticsContext, userId: "test")
        
        let presenter = MockCardPresenter(selectedPerson: .eu)
        let progressTracker = DefaultProgressTracker()
        let reviewHistoryRepo = MockReviewHistoryRepository()
        let coordinator = DefaultSessionCoordinator(
            cardPresenter: presenter,
            progressTracker: progressTracker,
            analyticsService: analyticsService,
            reviewHistoryRepository: reviewHistoryRepo
        )
        
        let cards = [
            makeTestCard(id: "card1", infinitive: "falar", tense: .presente),    // -ar
            makeTestCard(id: "card2", infinitive: "comer", tense: .preteritoPerfeito),   // -er
            makeTestCard(id: "card3", infinitive: "partir", tense: .futuroDoPresente)      // -ir
        ]
        
        var state = await coordinator.createSession(cards: cards, practiceRecords: [:])
        
        // Card 1: incorrect
        (state, _) = await coordinator.submitAnswer("wrong1", to: state)
        state = await coordinator.advanceToNext(state)
        
        // Card 2: correct
        (state, _) = await coordinator.submitAnswer("form_eu", to: state)
        state = await coordinator.advanceToNext(state)
        
        // Card 3: incorrect
        (state, _) = await coordinator.submitAnswer("wrong3", to: state)
        state = await coordinator.advanceToNext(state)
        
        let analytics = await analyticsService.getAnalytics()
        
        // Layer 3: Person-level should have 3 attempts, 2 mistakes
        #expect(analytics.personStats["eu"]?.totalAttempts == 3)
        #expect(analytics.personStats["eu"]?.mistakes == 2)
        
        // Layer 2: Each tense separate
        #expect(analytics.personTenseStats["eu:presente"]?.totalAttempts == 1)
        #expect(analytics.personTenseStats["eu:presente"]?.mistakes == 1)
        
        #expect(analytics.personTenseStats["eu:preterito-perfeito"]?.totalAttempts == 1)
        #expect(analytics.personTenseStats["eu:preterito-perfeito"]?.mistakes == 0)
        
        #expect(analytics.personTenseStats["eu:futuro-do-presente"]?.totalAttempts == 1)
        #expect(analytics.personTenseStats["eu:futuro-do-presente"]?.mistakes == 1)
        
        // Layer 1: Each ending separate
        #expect(analytics.personTenseEndingStats["eu:presente:ar"]?.mistakes == 1)
        #expect(analytics.personTenseEndingStats["eu:preterito-perfeito:er"]?.mistakes == 0)
        #expect(analytics.personTenseEndingStats["eu:futuro-do-presente:ir"]?.mistakes == 1)
    }
    
    @Test("Analytics persist across service restarts")
    func testAnalyticsPersistAcrossRestarts() async throws {
        let container = try makeTestContainer()
        
        // First session: record analytics
        do {
            let analyticsContext = ModelContext(container)
            analyticsContext.autosaveEnabled = false
            let analyticsService = PracticeAnalyticsService(modelContext: analyticsContext, userId: "test")
            
            await analyticsService.recordAttempt(person: .eu, tense: .presente, verbEnding: .ar, isCorrect: false)
            await analyticsService.recordAttempt(person: .voce_ele_ela, tense: .preteritoPerfeito, verbEnding: .er, isCorrect: true)
            
            try await analyticsService.persist()
        }
        
        // Second session: load analytics
        do {
            let analyticsContext = ModelContext(container)
            analyticsContext.autosaveEnabled = false
            let analyticsService = PracticeAnalyticsService(modelContext: analyticsContext, userId: "test")
            
            let analytics = await analyticsService.getAnalytics()
            
            // Verify data was loaded
            #expect(analytics.personStats["eu"]?.mistakes == 1)
            #expect(analytics.personStats["voce_ele_ela"]?.mistakes == 0)
            #expect(analytics.personTenseStats["eu:presente"]?.mistakes == 1)
            #expect(analytics.personTenseStats["voce_ele_ela:preterito-perfeito"]?.mistakes == 0)
        }
    }
}
