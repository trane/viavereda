import Testing
import Foundation
@testable import ViaVeredaCore

@Suite("Person Selection Algorithm Tests")
struct PersonSelectionAlgorithmTests {
    
    // MARK: - Test Helpers
    
    func makeTestCard(infinitive: String, tense: Tense) -> ConjugationCard {
        ConjugationCard(
            id: "test-\(infinitive)-\(tense.rawValue)",
            verbId: infinitive,
            infinitive: infinitive,
            tense: tense,
            cefrLevel: .a1,
            isIrregular: false,
            isReflexive: false,
            sentenceTemplate: "Eu ____ test.",
            conjugations: [
                .eu: "test_eu",
                .voce_ele_ela: "test_voce",
                .nos: "test_nos",
                .voces_eles_elas: "test_voces"
            ]
        )
    }
    
    func makeTestRecord() -> PracticeRecord {
        PracticeRecord(cardId: "test-card", cardType: .conjugation, isIrregular: false)
    }
    
    // MARK: - Layer Fallback Tests
    
    @Test("Layer 1 (ending-specific) used when ≥3 attempts available")
    func testLayer1UsedWhenSufficientData() async throws {
        let presenter = DefaultCardPresenter()
        let card = makeTestCard(infinitive: "falar", tense: .presente)
        let record = makeTestRecord()
        
        var analytics = UserPracticeAnalytics(userId: "test")
        
        // Add sufficient data to Layer 1 (person+tense+ending)
        // eu with high error rate, voce with low error rate
        analytics.personTenseEndingStats["eu:presente:ar"] = StatPair(mistakes: 8, totalAttempts: 10)
        analytics.personTenseEndingStats["voce_ele_ela:presente:ar"] = StatPair(mistakes: 1, totalAttempts: 10)
        analytics.personTenseEndingStats["nos:presente:ar"] = StatPair(mistakes: 2, totalAttempts: 10)
        analytics.personTenseEndingStats["voces_eles_elas:presente:ar"] = StatPair(mistakes: 0, totalAttempts: 10)
        
        // Run selection many times to verify weighting
        var selections: [Person: Int] = [:]
        for _ in 0..<100 {
            let (person, _) = await presenter.selectPerson(for: card, record: record, analytics: analytics)
            selections[person, default: 0] += 1
        }
        
        // eu should be selected most often (80% error rate)
        // voce_ele_ela should be selected sometimes (10% error rate)
        // nos should be selected sometimes (20% error rate)
        // voces_eles_elas should be selected rarely (0% error rate)
        
        // eu should have the most selections
        #expect(selections[.eu] ?? 0 > selections[.voce_ele_ela] ?? 0)
        #expect(selections[.eu] ?? 0 > selections[.nos] ?? 0)
    }
    
    @Test("Falls back to Layer 2 when Layer 1 insufficient")
    func testFallsBackToLayer2() async throws {
        let presenter = DefaultCardPresenter()
        let card = makeTestCard(infinitive: "falar", tense: .presente)
        let record = makeTestRecord()
        
        var analytics = UserPracticeAnalytics(userId: "test")
        
        // Layer 1 has insufficient data (< 3 attempts)
        analytics.personTenseEndingStats["eu:presente:ar"] = StatPair(mistakes: 1, totalAttempts: 2)
        
        // Layer 2 has sufficient data
        analytics.personTenseStats["eu:presente"] = StatPair(mistakes: 8, totalAttempts: 10)
        analytics.personTenseStats["voce_ele_ela:presente"] = StatPair(mistakes: 2, totalAttempts: 10)
        analytics.personTenseStats["nos:presente"] = StatPair(mistakes: 1, totalAttempts: 10)
        analytics.personTenseStats["voces_eles_elas:presente"] = StatPair(mistakes: 0, totalAttempts: 10)
        
        // Run selection many times
        var selections: [Person: Int] = [:]
        for _ in 0..<100 {
            let (person, _) = await presenter.selectPerson(for: card, record: record, analytics: analytics)
            selections[person, default: 0] += 1
        }
        
        // Should use Layer 2 data - eu should be selected most (80% error rate)
        #expect(selections[.eu] ?? 0 > selections[.voce_ele_ela] ?? 0)
        #expect(selections[.eu] ?? 0 > selections[.nos] ?? 0)
    }
    
    @Test("Falls back to Layer 3 when Layer 2 insufficient")
    func testFallsBackToLayer3() async throws {
        let presenter = DefaultCardPresenter()
        let card = makeTestCard(infinitive: "falar", tense: .presente)
        let record = makeTestRecord()
        
        var analytics = UserPracticeAnalytics(userId: "test")
        
        // Layer 1 and 2 have insufficient data
        analytics.personTenseEndingStats["eu:presente:ar"] = StatPair(mistakes: 1, totalAttempts: 2)
        analytics.personTenseStats["eu:presente"] = StatPair(mistakes: 1, totalAttempts: 2)
        
        // Layer 3 has sufficient data
        analytics.personStats["eu"] = StatPair(mistakes: 15, totalAttempts: 20)
        analytics.personStats["voce_ele_ela"] = StatPair(mistakes: 5, totalAttempts: 20)
        analytics.personStats["nos"] = StatPair(mistakes: 3, totalAttempts: 20)
        analytics.personStats["voces_eles_elas"] = StatPair(mistakes: 1, totalAttempts: 20)
        
        // Run selection many times
        var selections: [Person: Int] = [:]
        for _ in 0..<100 {
            let (person, _) = await presenter.selectPerson(for: card, record: record, analytics: analytics)
            selections[person, default: 0] += 1
        }
        
        // Should use Layer 3 data - eu should be selected most (75% error rate)
        #expect(selections[.eu] ?? 0 > selections[.voce_ele_ela] ?? 0)
        #expect(selections[.eu] ?? 0 > selections[.nos] ?? 0)
    }
    
    @Test("Falls back to random when no analytics data")
    func testFallsBackToRandom() async throws {
        let presenter = DefaultCardPresenter()
        let card = makeTestCard(infinitive: "falar", tense: .presente)
        let record = makeTestRecord()
        
        let analytics = UserPracticeAnalytics(userId: "test")  // Empty analytics
        
        // Run selection many times
        var selections: [Person: Int] = [:]
        for _ in 0..<100 {
            let (person, _) = await presenter.selectPerson(for: card, record: record, analytics: analytics)
            selections[person, default: 0] += 1
        }
        
        // All persons should be selected with roughly equal probability
        // Each person should be selected at least a few times in 100 runs
        #expect(selections.count == 4)  // All 4 persons selected
        for count in selections.values {
            #expect(count > 5)  // At least some selections for each
        }
    }
    
    // MARK: - Weighted Selection Tests
    
    @Test("Weighted selection favors higher error rates")
    func testWeightedSelectionFavorsErrors() async throws {
        let presenter = DefaultCardPresenter()
        let card = makeTestCard(infinitive: "falar", tense: .presente)
        let record = makeTestRecord()
        
        var analytics = UserPracticeAnalytics(userId: "test")
        
        // Create stark contrast in error rates
        analytics.personTenseEndingStats["eu:presente:ar"] = StatPair(mistakes: 9, totalAttempts: 10)  // 90%
        analytics.personTenseEndingStats["voce_ele_ela:presente:ar"] = StatPair(mistakes: 1, totalAttempts: 10)  // 10%
        analytics.personTenseEndingStats["nos:presente:ar"] = StatPair(mistakes: 0, totalAttempts: 10)  // 0%
        analytics.personTenseEndingStats["voces_eles_elas:presente:ar"] = StatPair(mistakes: 0, totalAttempts: 10)  // 0%
        
        // Run selection many times
        var selections: [Person: Int] = [:]
        for _ in 0..<1000 {
            let (person, _) = await presenter.selectPerson(for: card, record: record, analytics: analytics)
            selections[person, default: 0] += 1
        }
        
        // eu should dominate selection (90% of total weight)
        let euSelections = selections[.eu] ?? 0
        let voceSelections = selections[.voce_ele_ela] ?? 0
        
        // eu should be selected roughly 9x more than voce
        #expect(euSelections > voceSelections * 5)  // Allow some variance
    }
    
    @Test("All-zero error rates fall back to random")
    func testAllZeroErrorsFallBackToRandom() async throws {
        let presenter = DefaultCardPresenter()
        let card = makeTestCard(infinitive: "falar", tense: .presente)
        let record = makeTestRecord()
        
        var analytics = UserPracticeAnalytics(userId: "test")
        
        // All persons have 0% error rate
        analytics.personTenseEndingStats["eu:presente:ar"] = StatPair(mistakes: 0, totalAttempts: 10)
        analytics.personTenseEndingStats["voce_ele_ela:presente:ar"] = StatPair(mistakes: 0, totalAttempts: 10)
        analytics.personTenseEndingStats["nos:presente:ar"] = StatPair(mistakes: 0, totalAttempts: 10)
        analytics.personTenseEndingStats["voces_eles_elas:presente:ar"] = StatPair(mistakes: 0, totalAttempts: 10)
        
        // Run selection many times
        var selections: [Person: Int] = [:]
        for _ in 0..<100 {
            let (person, _) = await presenter.selectPerson(for: card, record: record, analytics: analytics)
            selections[person, default: 0] += 1
        }
        
        // Should fall back to random - all persons should be selected
        #expect(selections.count == 4)
        for count in selections.values {
            #expect(count > 5)  // Roughly equal distribution
        }
    }
    
    // MARK: - Edge Cases
    
    @Test("Subject variant is randomly selected from person variants")
    func testSubjectVariantRandomlySelected() async throws {
        let presenter = DefaultCardPresenter()
        let card = makeTestCard(infinitive: "falar", tense: .presente)
        let record = makeTestRecord()
        
        var analytics = UserPracticeAnalytics(userId: "test")
        
        // Force selection of voce_ele_ela which has 3 variants
        analytics.personTenseEndingStats["voce_ele_ela:presente:ar"] = StatPair(mistakes: 10, totalAttempts: 10)
        analytics.personTenseEndingStats["eu:presente:ar"] = StatPair(mistakes: 0, totalAttempts: 10)
        analytics.personTenseEndingStats["nos:presente:ar"] = StatPair(mistakes: 0, totalAttempts: 10)
        analytics.personTenseEndingStats["voces_eles_elas:presente:ar"] = StatPair(mistakes: 0, totalAttempts: 10)
        
        var variants: Set<String> = []
        for _ in 0..<50 {
            let (_, variant) = await presenter.selectPerson(for: card, record: record, analytics: analytics)
            variants.insert(variant)
        }
        
        // Should see multiple variants (voce, ele, ela)
        #expect(variants.count > 1)
    }
    
    @Test("Different verb endings use correct analytics layer")
    func testDifferentVerbEndingsUseCorrectLayer() async throws {
        let presenter = DefaultCardPresenter()
        let record = makeTestRecord()
        
        var analytics = UserPracticeAnalytics(userId: "test")
        
        // Set up different error rates for different endings
        analytics.personTenseEndingStats["eu:presente:ar"] = StatPair(mistakes: 9, totalAttempts: 10)
        analytics.personTenseEndingStats["eu:presente:er"] = StatPair(mistakes: 1, totalAttempts: 10)
        analytics.personTenseEndingStats["eu:presente:ir"] = StatPair(mistakes: 5, totalAttempts: 10)
        
        analytics.personTenseEndingStats["voce_ele_ela:presente:ar"] = StatPair(mistakes: 0, totalAttempts: 10)
        analytics.personTenseEndingStats["voce_ele_ela:presente:er"] = StatPair(mistakes: 0, totalAttempts: 10)
        analytics.personTenseEndingStats["voce_ele_ela:presente:ir"] = StatPair(mistakes: 0, totalAttempts: 10)
        
        analytics.personTenseEndingStats["nos:presente:ar"] = StatPair(mistakes: 0, totalAttempts: 10)
        analytics.personTenseEndingStats["nos:presente:er"] = StatPair(mistakes: 0, totalAttempts: 10)
        analytics.personTenseEndingStats["nos:presente:ir"] = StatPair(mistakes: 0, totalAttempts: 10)
        
        analytics.personTenseEndingStats["voces_eles_elas:presente:ar"] = StatPair(mistakes: 0, totalAttempts: 10)
        analytics.personTenseEndingStats["voces_eles_elas:presente:er"] = StatPair(mistakes: 0, totalAttempts: 10)
        analytics.personTenseEndingStats["voces_eles_elas:presente:ir"] = StatPair(mistakes: 0, totalAttempts: 10)
        
        // Test -ar verb
        let arCard = makeTestCard(infinitive: "falar", tense: .presente)
        var arSelections: [Person: Int] = [:]
        for _ in 0..<100 {
            let (person, _) = await presenter.selectPerson(for: arCard, record: record, analytics: analytics)
            arSelections[person, default: 0] += 1
        }
        
        // Test -er verb
        let erCard = makeTestCard(infinitive: "comer", tense: .presente)
        var erSelections: [Person: Int] = [:]
        for _ in 0..<100 {
            let (person, _) = await presenter.selectPerson(for: erCard, record: record, analytics: analytics)
            erSelections[person, default: 0] += 1
        }
        
        // -ar should heavily favor eu (90% error)
        #expect(arSelections[.eu] ?? 0 > 50)
        
        // -er should not heavily favor eu (10% error)
        #expect(erSelections[.eu] ?? 0 < 50)
    }
}
