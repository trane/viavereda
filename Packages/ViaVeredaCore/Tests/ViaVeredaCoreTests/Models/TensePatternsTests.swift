import Testing
@testable import ViaVeredaCore

struct TensePatternsTests {

    // MARK: - Person Patterns Tests

    @Test("Extract person patterns for a specific tense")
    func extractPersonPatterns() {
        // Arrange: Create analytics with data for presente tense
        var analytics = UserPracticeAnalytics(userId: "test")
        analytics.personTenseStats["eu:presente"] = StatPair(mistakes: 3, totalAttempts: 10)
        analytics.personTenseStats["voce_ele_ela:presente"] = StatPair(mistakes: 1, totalAttempts: 10)
        analytics.personTenseStats["nos:presente"] = StatPair(mistakes: 5, totalAttempts: 10)

        // Act
        let patterns = TensePatterns(tense: .presente, analytics: analytics)

        // Assert: Should extract 3 person patterns
        #expect(patterns.personStats.count == 3)

        // Should be sorted by error rate (highest first)
        #expect(patterns.personStats[0].person == .nos)
        #expect(patterns.personStats[0].errorRate == 0.5)
        #expect(patterns.personStats[1].person == .eu)
        #expect(patterns.personStats[1].errorRate == 0.3)
        #expect(patterns.personStats[2].person == .voce_ele_ela)
        #expect(patterns.personStats[2].errorRate == 0.1)
    }

    @Test("Person patterns only include data for the specified tense")
    func personPatternsOnlyForSpecifiedTense() {
        // Arrange: Create analytics with data for multiple tenses
        var analytics = UserPracticeAnalytics(userId: "test")
        analytics.personTenseStats["eu:presente"] = StatPair(mistakes: 3, totalAttempts: 10)
        analytics.personTenseStats["eu:preteritoPerfeito"] = StatPair(mistakes: 5, totalAttempts: 10)

        // Act: Request patterns for presente only
        let patterns = TensePatterns(tense: .presente, analytics: analytics)

        // Assert: Should only include presente data
        #expect(patterns.personStats.count == 1)
        #expect(patterns.personStats[0].person == .eu)
        #expect(patterns.personStats[0].errorRate == 0.3)
    }

    @Test("Person pattern display names use first subject variant")
    func personPatternDisplayNames() {
        // Arrange
        var analytics = UserPracticeAnalytics(userId: "test")
        analytics.personTenseStats["eu:presente"] = StatPair(mistakes: 1, totalAttempts: 10)
        analytics.personTenseStats["voce_ele_ela:presente"] = StatPair(mistakes: 1, totalAttempts: 10)

        // Act
        let patterns = TensePatterns(tense: .presente, analytics: analytics)

        // Assert
        let euPattern = patterns.personStats.first { $0.person == .eu }
        let vocePattern = patterns.personStats.first { $0.person == .voce_ele_ela }

        #expect(euPattern?.displayName == "eu")
        #expect(vocePattern?.displayName == "você")
    }

    // MARK: - Ending Patterns Tests

    @Test("Extract ending patterns aggregated across all persons")
    func extractEndingPatterns() {
        // Arrange: Create analytics with data for multiple persons and endings
        var analytics = UserPracticeAnalytics(userId: "test")

        // -ar verbs: 2 mistakes out of 20 attempts across two persons
        analytics.personTenseEndingStats["eu:presente:ar"] = StatPair(mistakes: 1, totalAttempts: 10)
        analytics.personTenseEndingStats["voce_ele_ela:presente:ar"] = StatPair(mistakes: 1, totalAttempts: 10)

        // -er verbs: 6 mistakes out of 20 attempts
        analytics.personTenseEndingStats["eu:presente:er"] = StatPair(mistakes: 3, totalAttempts: 10)
        analytics.personTenseEndingStats["voce_ele_ela:presente:er"] = StatPair(mistakes: 3, totalAttempts: 10)

        // -ir verbs: 10 mistakes out of 20 attempts
        analytics.personTenseEndingStats["eu:presente:ir"] = StatPair(mistakes: 5, totalAttempts: 10)
        analytics.personTenseEndingStats["voce_ele_ela:presente:ir"] = StatPair(mistakes: 5, totalAttempts: 10)

        // Act
        let patterns = TensePatterns(tense: .presente, analytics: analytics)

        // Assert: Should have 3 ending patterns
        #expect(patterns.endingStats.count == 3)

        // Should be sorted by error rate (highest first)
        #expect(patterns.endingStats[0].ending == .ir)
        #expect(patterns.endingStats[0].errorRate == 0.5)
        #expect(patterns.endingStats[0].totalAttempts == 20)

        #expect(patterns.endingStats[1].ending == .er)
        #expect(patterns.endingStats[1].errorRate == 0.3)
        #expect(patterns.endingStats[1].totalAttempts == 20)

        #expect(patterns.endingStats[2].ending == .ar)
        #expect(patterns.endingStats[2].errorRate == 0.1)
        #expect(patterns.endingStats[2].totalAttempts == 20)
    }

    @Test("Ending patterns only include data for the specified tense")
    func endingPatternsOnlyForSpecifiedTense() {
        // Arrange
        var analytics = UserPracticeAnalytics(userId: "test")
        analytics.personTenseEndingStats["eu:presente:ar"] = StatPair(mistakes: 1, totalAttempts: 10)
        analytics.personTenseEndingStats["eu:preteritoPerfeito:ar"] = StatPair(mistakes: 5, totalAttempts: 10)

        // Act: Request patterns for presente only
        let patterns = TensePatterns(tense: .presente, analytics: analytics)

        // Assert: Should only include presente data
        let arPattern = patterns.endingStats.first { $0.ending == .ar }
        #expect(arPattern?.errorRate == 0.1)
        #expect(arPattern?.totalAttempts == 10)
    }

    @Test("Ending pattern display names have hyphen prefix")
    func endingPatternDisplayNames() {
        // Arrange
        var analytics = UserPracticeAnalytics(userId: "test")
        analytics.personTenseEndingStats["eu:presente:ar"] = StatPair(mistakes: 1, totalAttempts: 10)
        analytics.personTenseEndingStats["eu:presente:er"] = StatPair(mistakes: 1, totalAttempts: 10)
        analytics.personTenseEndingStats["eu:presente:ir"] = StatPair(mistakes: 1, totalAttempts: 10)

        // Act
        let patterns = TensePatterns(tense: .presente, analytics: analytics)

        // Assert
        let arPattern = patterns.endingStats.first { $0.ending == .ar }
        let erPattern = patterns.endingStats.first { $0.ending == .er }
        let irPattern = patterns.endingStats.first { $0.ending == .ir }

        #expect(arPattern?.displayName == "-ar")
        #expect(erPattern?.displayName == "-er")
        #expect(irPattern?.displayName == "-ir")
    }

    // MARK: - Sufficient Data Tests

    @Test("Sufficient data requires at least 5 total attempts")
    func sufficientDataThreshold() {
        // Arrange: 4 attempts (below threshold)
        var analyticsInsufficient = UserPracticeAnalytics(userId: "test")
        analyticsInsufficient.personTenseStats["eu:presente"] = StatPair(mistakes: 1, totalAttempts: 4)

        // Act
        let patternsInsufficient = TensePatterns(tense: .presente, analytics: analyticsInsufficient)

        // Assert
        #expect(patternsInsufficient.hasSufficientData == false)

        // Arrange: 5 attempts (at threshold)
        var analyticsSufficient = UserPracticeAnalytics(userId: "test")
        analyticsSufficient.personTenseStats["eu:presente"] = StatPair(mistakes: 1, totalAttempts: 5)

        // Act
        let patternsSufficient = TensePatterns(tense: .presente, analytics: analyticsSufficient)

        // Assert
        #expect(patternsSufficient.hasSufficientData == true)
    }

    @Test("Sufficient data aggregates across all persons")
    func sufficientDataAggregatesAcrossPersons() {
        // Arrange: 3 persons with 2 attempts each = 6 total
        var analytics = UserPracticeAnalytics(userId: "test")
        analytics.personTenseStats["eu:presente"] = StatPair(mistakes: 0, totalAttempts: 2)
        analytics.personTenseStats["voce_ele_ela:presente"] = StatPair(mistakes: 0, totalAttempts: 2)
        analytics.personTenseStats["nos:presente"] = StatPair(mistakes: 0, totalAttempts: 2)

        // Act
        let patterns = TensePatterns(tense: .presente, analytics: analytics)

        // Assert
        #expect(patterns.hasSufficientData == true)
    }

    // MARK: - Empty Data Tests

    @Test("Empty analytics produces empty patterns")
    func emptyAnalytics() {
        // Arrange
        let analytics = UserPracticeAnalytics(userId: "test")

        // Act
        let patterns = TensePatterns(tense: .presente, analytics: analytics)

        // Assert
        #expect(patterns.personStats.isEmpty)
        #expect(patterns.endingStats.isEmpty)
        #expect(patterns.hasSufficientData == false)
    }

    @Test("Patterns only include persons with attempts greater than zero")
    func skipZeroAttemptPersons() {
        // Arrange
        var analytics = UserPracticeAnalytics(userId: "test")
        analytics.personTenseStats["eu:presente"] = StatPair(mistakes: 1, totalAttempts: 10)
        // Note: No data for other persons

        // Act
        let patterns = TensePatterns(tense: .presente, analytics: analytics)

        // Assert: Should only have 1 person pattern
        #expect(patterns.personStats.count == 1)
        #expect(patterns.personStats[0].person == .eu)
    }

    @Test("Patterns only include endings with attempts greater than zero")
    func skipZeroAttemptEndings() {
        // Arrange: Only -ar verbs practiced
        var analytics = UserPracticeAnalytics(userId: "test")
        analytics.personTenseEndingStats["eu:presente:ar"] = StatPair(mistakes: 1, totalAttempts: 10)
        // Note: No data for -er or -ir

        // Act
        let patterns = TensePatterns(tense: .presente, analytics: analytics)

        // Assert: Should only have 1 ending pattern
        #expect(patterns.endingStats.count == 1)
        #expect(patterns.endingStats[0].ending == .ar)
    }
}
