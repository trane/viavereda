import Foundation

public protocol CardPresenter: Sendable {
    func selectPerson(for card: ConjugationCard,
                     record: PracticeRecord,
                     analytics: UserPracticeAnalytics) async -> (person: Person, subjectVariant: String)
    func formatQuestion(card: ConjugationCard, person: Person,
                       subjectVariant: String) -> String
    func validateAnswer(_ userAnswer: String, card: ConjugationCard,
                       person: Person) -> Bool
    func getCorrectAnswer(card: ConjugationCard, person: Person) -> String
}

public struct DefaultCardPresenter: CardPresenter, Sendable {
    public init() {}

    public func selectPerson(for card: ConjugationCard,
                            record: PracticeRecord,
                            analytics: UserPracticeAnalytics) async -> (person: Person, subjectVariant: String) {
        let allPersons = Person.allCases
        let verbEnding = VerbEnding.from(infinitive: card.infinitive)
        
        // Layered weighting strategy: Try from most specific to least specific
        
        // Layer 1: Person + Tense + Ending (most specific)
        if let person = selectFromLayer1(tense: card.tense, ending: verbEnding, persons: allPersons, analytics: analytics) {
            let subjectVariant = person.subjectVariants.randomElement() ?? person.rawValue
            return (person, subjectVariant)
        }
        
        // Layer 2: Person + Tense
        if let person = selectFromLayer2(tense: card.tense, persons: allPersons, analytics: analytics) {
            let subjectVariant = person.subjectVariants.randomElement() ?? person.rawValue
            return (person, subjectVariant)
        }
        
        // Layer 3: Person-level stats
        if let person = selectFromLayer3(persons: allPersons, analytics: analytics) {
            let subjectVariant = person.subjectVariants.randomElement() ?? person.rawValue
            return (person, subjectVariant)
        }
        
        // Layer 4: Pure random (fallback)
        let person = allPersons.randomElement() ?? .eu
        let subjectVariant = person.subjectVariants.randomElement() ?? person.rawValue
        return (person, subjectVariant)
    }
    
    // MARK: - Layer Selection Helpers
    
    /// Layer 1: Select person based on person+tense+ending stats (≥3 attempts required)
    private func selectFromLayer1(
        tense: Tense,
        ending: VerbEnding,
        persons: [Person],
        analytics: UserPracticeAnalytics
    ) -> Person? {
        var weights: [(Person, Double)] = []

        for person in persons {
            let key = "\(person.rawValue):\(tense.rawValue):\(ending.rawValue)"
            if let stat = analytics.personTenseEndingStats[key], stat.totalAttempts >= 3 {
                // Give 0% error rate a minimum weight to enable meaningful practice distribution
                // Minimum weight of 0.1 ensures persons with low/zero errors still get ~25% of practice
                let weight = max(stat.errorRate, 0.1)
                weights.append((person, weight))
            }
        }

        return selectWeighted(from: weights)
    }
    
    /// Layer 2: Select person based on person+tense stats (≥3 attempts required)
    private func selectFromLayer2(
        tense: Tense,
        persons: [Person],
        analytics: UserPracticeAnalytics
    ) -> Person? {
        var weights: [(Person, Double)] = []

        for person in persons {
            let key = "\(person.rawValue):\(tense.rawValue)"
            if let stat = analytics.personTenseStats[key], stat.totalAttempts >= 3 {
                // Give 0% error rate a minimum weight to enable meaningful practice distribution
                let weight = max(stat.errorRate, 0.1)
                weights.append((person, weight))
            }
        }

        return selectWeighted(from: weights)
    }
    
    /// Layer 3: Select person based on person-level stats (≥3 attempts required)
    private func selectFromLayer3(
        persons: [Person],
        analytics: UserPracticeAnalytics
    ) -> Person? {
        var weights: [(Person, Double)] = []

        for person in persons {
            if let stat = analytics.personStats[person.rawValue], stat.totalAttempts >= 3 {
                // Give 0% error rate a minimum weight to enable meaningful practice distribution
                let weight = max(stat.errorRate, 0.1)
                weights.append((person, weight))
            }
        }

        return selectWeighted(from: weights)
    }
    
    /// Weighted random selection based on error rates
    /// - Returns: nil if no weights, or all error rates are 0%
    private func selectWeighted(from weights: [(Person, Double)]) -> Person? {
        guard !weights.isEmpty else { return nil }
        
        let totalWeight = weights.reduce(0.0) { $0 + $1.1 }
        
        // If all error rates are 0%, fall back to nil (will use next layer or random)
        guard totalWeight > 0 else { return nil }
        
        let random = Double.random(in: 0..<totalWeight)
        var accumulated = 0.0
        
        for (person, weight) in weights {
            accumulated += weight
            if random < accumulated {
                return person
            }
        }
        
        // Fallback to last person if floating point rounding issues
        return weights.last?.0
    }

    public func formatQuestion(card: ConjugationCard, person: Person,
                              subjectVariant: String) -> String {
        return card.questionText(for: person)
    }

    public func validateAnswer(_ userAnswer: String, card: ConjugationCard,
                              person: Person) -> Bool {
        let correctAnswer = card.correctAnswer(for: person)

        // Normalize whitespace: replace all whitespace chars with space, then collapse multiple spaces
        // This handles non-breaking spaces, tabs, and multiple spaces
        let normalize: (String) -> String = { str in
            return str
                .components(separatedBy: .whitespacesAndNewlines)
                .filter { !$0.isEmpty }
                .joined(separator: " ")
                .lowercased()
        }

        return normalize(userAnswer) == normalize(correctAnswer)
    }

    public func getCorrectAnswer(card: ConjugationCard, person: Person) -> String {
        return card.correctAnswer(for: person)
    }
}
