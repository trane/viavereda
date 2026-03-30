import Foundation

public struct KnowledgeScoreCalculator: Sendable {
    public static let masteryThresholdDays = 14

    public init() {}

    public func score(
        for preset: Preset,
        cards: [ConjugationCard],
        practiceRecords: [String: PracticeRecord]
    ) -> Double {
        let matchingCards = cards.filter { card in
            guard preset.tenses.contains(card.tense) else { return false }

            if let verbs = preset.verbs {
                return verbs.contains(card.verbId)
            }

            return true
        }

        guard !matchingCards.isEmpty else {
            return 0.0
        }

        let masteredCount = matchingCards.reduce(0) { count, card in
            guard let record = practiceRecords[card.id] else {
                return count
            }

            if record.interval >= Self.masteryThresholdDays {
                return count + 1
            }

            return count
        }

        return Double(masteredCount) / Double(matchingCards.count)
    }
}
