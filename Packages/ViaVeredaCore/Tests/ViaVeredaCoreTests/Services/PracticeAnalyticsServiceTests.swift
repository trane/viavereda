import Testing
import Foundation
import SwiftData
@testable import ViaVeredaCore

@Suite("PracticeAnalyticsService Tests")
struct PracticeAnalyticsServiceTests {
    
    // MARK: - Test Helpers
    
    func makeTestContainer() throws -> ModelContainer {
        let schema = Schema([
            PracticeStatEntity.self
        ])
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [config])
    }
    
    func makeTestService(container: ModelContainer) -> PracticeAnalyticsService {
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return PracticeAnalyticsService(modelContext: context, userId: "test-user")
    }
    
    // MARK: - Recording Tests
    
    @Test("Recording first-attempt mistake increments all three stat levels")
    func testRecordMistakeIncrementsAllLevels() async throws {
        let container = try makeTestContainer()
        let service = makeTestService(container: container)
        
        // Record a mistake
        await service.recordAttempt(
            person: .eu,
            tense: .presente,
            verbEnding: .ar,
            isCorrect: false
        )
        
        let analytics = await service.getAnalytics()
        
        // Layer 3: Person-level
        let personStat = analytics.personStats["eu"]
        #expect(personStat?.mistakes == 1)
        #expect(personStat?.totalAttempts == 1)
        #expect(personStat?.errorRate == 1.0)
        
        // Layer 2: Person+Tense
        let personTenseStat = analytics.personTenseStats["eu:presente"]
        #expect(personTenseStat?.mistakes == 1)
        #expect(personTenseStat?.totalAttempts == 1)
        #expect(personTenseStat?.errorRate == 1.0)
        
        // Layer 1: Person+Tense+Ending
        let personTenseEndingStat = analytics.personTenseEndingStats["eu:presente:ar"]
        #expect(personTenseEndingStat?.mistakes == 1)
        #expect(personTenseEndingStat?.totalAttempts == 1)
        #expect(personTenseEndingStat?.errorRate == 1.0)
    }
    
    @Test("Recording first-attempt success increments totals, not mistakes")
    func testRecordSuccessIncrementsOnlyTotals() async throws {
        let container = try makeTestContainer()
        let service = makeTestService(container: container)
        
        // Record a success
        await service.recordAttempt(
            person: .eu,
            tense: .presente,
            verbEnding: .ar,
            isCorrect: true
        )
        
        let analytics = await service.getAnalytics()
        
        // All three levels should have 0 mistakes but 1 attempt
        #expect(analytics.personStats["eu"]?.mistakes == 0)
        #expect(analytics.personStats["eu"]?.totalAttempts == 1)
        #expect(analytics.personStats["eu"]?.errorRate == 0.0)
        
        #expect(analytics.personTenseStats["eu:presente"]?.mistakes == 0)
        #expect(analytics.personTenseStats["eu:presente"]?.totalAttempts == 1)
        
        #expect(analytics.personTenseEndingStats["eu:presente:ar"]?.mistakes == 0)
        #expect(analytics.personTenseEndingStats["eu:presente:ar"]?.totalAttempts == 1)
    }
    
    @Test("Error rate calculation is correct")
    func testErrorRateCalculation() async throws {
        let container = try makeTestContainer()
        let service = makeTestService(container: container)
        
        // Record 3 attempts: 2 correct, 1 incorrect
        await service.recordAttempt(person: .eu, tense: .presente, verbEnding: .ar, isCorrect: true)
        await service.recordAttempt(person: .eu, tense: .presente, verbEnding: .ar, isCorrect: false)
        await service.recordAttempt(person: .eu, tense: .presente, verbEnding: .ar, isCorrect: true)
        
        let analytics = await service.getAnalytics()
        let stat = analytics.personTenseEndingStats["eu:presente:ar"]
        
        #expect(stat?.mistakes == 1)
        #expect(stat?.totalAttempts == 3)
        #expect(stat?.errorRate == 1.0/3.0)
    }
    
    // MARK: - Persistence Tests
    
    @Test("Persist and load round-trip preserves data")
    func testPersistAndLoadRoundTrip() async throws {
        let container = try makeTestContainer()
        let service = makeTestService(container: container)
        
        // Record some attempts
        await service.recordAttempt(person: .eu, tense: .presente, verbEnding: .ar, isCorrect: false)
        await service.recordAttempt(person: .voce_ele_ela, tense: .preteritoPerfeito, verbEnding: .er, isCorrect: true)
        await service.recordAttempt(person: .nos, tense: .futuroDoPresente, verbEnding: .ir, isCorrect: false)
        
        // Persist to database
        try await service.persist()
        
        // Create a new service instance (simulating app restart)
        let newService = makeTestService(container: container)
        let analytics = await newService.getAnalytics()
        
        // Verify data was loaded correctly
        #expect(analytics.personStats["eu"]?.mistakes == 1)
        #expect(analytics.personStats["eu"]?.totalAttempts == 1)
        
        #expect(analytics.personStats["voce_ele_ela"]?.mistakes == 0)
        #expect(analytics.personStats["voce_ele_ela"]?.totalAttempts == 1)
        
        #expect(analytics.personStats["nos"]?.mistakes == 1)
        #expect(analytics.personStats["nos"]?.totalAttempts == 1)
        
        #expect(analytics.personTenseStats["eu:presente"]?.mistakes == 1)
        #expect(analytics.personTenseStats["voce_ele_ela:preterito-perfeito"]?.mistakes == 0)
        #expect(analytics.personTenseStats["nos:futuro-do-presente"]?.mistakes == 1)

        #expect(analytics.personTenseEndingStats["eu:presente:ar"]?.mistakes == 1)
        #expect(analytics.personTenseEndingStats["voce_ele_ela:preterito-perfeito:er"]?.mistakes == 0)
        #expect(analytics.personTenseEndingStats["nos:futuro-do-presente:ir"]?.mistakes == 1)
    }
    
    @Test("Multiple attempts accumulate correctly")
    func testMultipleAttemptsAccumulate() async throws {
        let container = try makeTestContainer()
        let service = makeTestService(container: container)
        
        // Record multiple attempts for same person/tense/ending
        for i in 0..<10 {
            let isCorrect = i % 3 == 0  // 4 mistakes, 6 successes
            await service.recordAttempt(person: .eu, tense: .presente, verbEnding: .ar, isCorrect: isCorrect)
        }
        
        let analytics = await service.getAnalytics()
        let stat = analytics.personTenseEndingStats["eu:presente:ar"]
        
        #expect(stat?.totalAttempts == 10)
        #expect(stat?.mistakes == 6)  // indices 1,2,4,5,7,8 are incorrect
        #expect(stat?.errorRate == 0.6)
    }
    
    // MARK: - Multi-Layer Tests
    
    @Test("Different verb endings tracked separately")
    func testDifferentEndingsSeparate() async throws {
        let container = try makeTestContainer()
        let service = makeTestService(container: container)
        
        // Record attempts for different verb endings with same person/tense
        await service.recordAttempt(person: .eu, tense: .presente, verbEnding: .ar, isCorrect: false)
        await service.recordAttempt(person: .eu, tense: .presente, verbEnding: .er, isCorrect: true)
        await service.recordAttempt(person: .eu, tense: .presente, verbEnding: .ir, isCorrect: false)
        
        let analytics = await service.getAnalytics()
        
        // Layer 1 should have separate stats for each ending
        #expect(analytics.personTenseEndingStats["eu:presente:ar"]?.mistakes == 1)
        #expect(analytics.personTenseEndingStats["eu:presente:er"]?.mistakes == 0)
        #expect(analytics.personTenseEndingStats["eu:presente:ir"]?.mistakes == 1)
        
        // Layer 2 should aggregate across endings
        #expect(analytics.personTenseStats["eu:presente"]?.totalAttempts == 3)
        #expect(analytics.personTenseStats["eu:presente"]?.mistakes == 2)
        
        // Layer 3 should aggregate everything
        #expect(analytics.personStats["eu"]?.totalAttempts == 3)
        #expect(analytics.personStats["eu"]?.mistakes == 2)
    }
    
    @Test("Different tenses tracked separately")
    func testDifferentTensesSeparate() async throws {
        let container = try makeTestContainer()
        let service = makeTestService(container: container)
        
        // Record attempts for different tenses with same person/ending
        await service.recordAttempt(person: .eu, tense: .presente, verbEnding: .ar, isCorrect: false)
        await service.recordAttempt(person: .eu, tense: .preteritoPerfeito, verbEnding: .ar, isCorrect: true)
        await service.recordAttempt(person: .eu, tense: .futuroDoPresente, verbEnding: .ar, isCorrect: false)
        
        let analytics = await service.getAnalytics()
        
        // Layer 2 should have separate stats for each tense
        #expect(analytics.personTenseStats["eu:presente"]?.mistakes == 1)
        #expect(analytics.personTenseStats["eu:preterito-perfeito"]?.mistakes == 0)
        #expect(analytics.personTenseStats["eu:futuro-do-presente"]?.mistakes == 1)
        
        // Layer 3 should aggregate
        #expect(analytics.personStats["eu"]?.totalAttempts == 3)
        #expect(analytics.personStats["eu"]?.mistakes == 2)
    }
    
    @Test("Different persons tracked separately")
    func testDifferentPersonsSeparate() async throws {
        let container = try makeTestContainer()
        let service = makeTestService(container: container)
        
        // Record attempts for different persons
        await service.recordAttempt(person: .eu, tense: .presente, verbEnding: .ar, isCorrect: false)
        await service.recordAttempt(person: .voce_ele_ela, tense: .presente, verbEnding: .ar, isCorrect: true)
        await service.recordAttempt(person: .nos, tense: .presente, verbEnding: .ar, isCorrect: false)
        await service.recordAttempt(person: .voces_eles_elas, tense: .presente, verbEnding: .ar, isCorrect: true)
        
        let analytics = await service.getAnalytics()
        
        // Each person should have separate stats
        #expect(analytics.personStats["eu"]?.mistakes == 1)
        #expect(analytics.personStats["voce_ele_ela"]?.mistakes == 0)
        #expect(analytics.personStats["nos"]?.mistakes == 1)
        #expect(analytics.personStats["voces_eles_elas"]?.mistakes == 0)
        
        #expect(analytics.personStats["eu"]?.totalAttempts == 1)
        #expect(analytics.personStats["voce_ele_ela"]?.totalAttempts == 1)
        #expect(analytics.personStats["nos"]?.totalAttempts == 1)
        #expect(analytics.personStats["voces_eles_elas"]?.totalAttempts == 1)
    }
}
