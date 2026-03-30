import Foundation

/// Personalized patterns for a specific tense, extracted from practice analytics
public struct TensePatterns: Sendable {
    public let tense: Tense
    public let personStats: [PersonPattern]
    public let endingStats: [EndingPattern]
    public let hasSufficientData: Bool

    /// Minimum attempts required to show patterns (prevent noise from small samples)
    private static let minimumAttempts = 5

    public init(tense: Tense, analytics: UserPracticeAnalytics) {
        self.tense = tense

        // Extract person-level patterns for this tense
        var personPatterns: [PersonPattern] = []
        for person in Person.allCases {
            let key = "\(person.rawValue):\(tense.rawValue)"
            if let stat = analytics.personTenseStats[key], stat.totalAttempts > 0 {
                personPatterns.append(PersonPattern(
                    person: person,
                    errorRate: stat.errorRate,
                    totalAttempts: stat.totalAttempts
                ))
            }
        }
        self.personStats = personPatterns.sorted { $0.errorRate > $1.errorRate }

        // Extract ending-level patterns for this tense
        var endingPatterns: [EndingPattern] = []
        for ending in [VerbEnding.ar, VerbEnding.er, VerbEnding.ir] {
            var totalMistakes = 0
            var totalAttempts = 0

            // Aggregate across all persons for this tense+ending combination
            for person in Person.allCases {
                let key = "\(person.rawValue):\(tense.rawValue):\(ending.rawValue)"
                if let stat = analytics.personTenseEndingStats[key] {
                    totalMistakes += stat.mistakes
                    totalAttempts += stat.totalAttempts
                }
            }

            if totalAttempts > 0 {
                endingPatterns.append(EndingPattern(
                    ending: ending,
                    errorRate: Double(totalMistakes) / Double(totalAttempts),
                    totalAttempts: totalAttempts
                ))
            }
        }
        self.endingStats = endingPatterns.sorted { $0.errorRate > $1.errorRate }

        // Determine if we have sufficient data
        let totalTenseAttempts = personPatterns.reduce(0) { $0 + $1.totalAttempts }
        self.hasSufficientData = totalTenseAttempts >= Self.minimumAttempts
    }
}

/// Error rate pattern for a specific person in a tense
public struct PersonPattern: Sendable, Identifiable {
    public let person: Person
    public let errorRate: Double
    public let totalAttempts: Int

    public var id: String { person.rawValue }

    /// Display name for the person (first subject variant)
    public var displayName: String {
        person.subjectVariants.first ?? person.rawValue
    }
}

/// Error rate pattern for a specific verb ending in a tense
public struct EndingPattern: Sendable, Identifiable {
    public let ending: VerbEnding
    public let errorRate: Double
    public let totalAttempts: Int

    public var id: String { ending.rawValue }

    /// Display name for the ending
    public var displayName: String {
        "-\(ending.rawValue)"
    }
}
