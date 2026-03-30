import Foundation

public protocol CardSelector: Sendable {
    func selectCardsForSession(
        allCards: [ConjugationCard],
        practiceRecords: [String: PracticeRecord],
        settings: UserSettings,
        preset: Preset?,
        maxCards: Int
    ) -> [ConjugationCard]
}

public struct DefaultCardSelector: CardSelector, Sendable {
    public init() {}

    public func selectCardsForSession(
        allCards: [ConjugationCard],
        practiceRecords: [String: PracticeRecord],
        settings: UserSettings,
        preset: Preset?,
        maxCards: Int
    ) -> [ConjugationCard] {
        // 1. Filter by preset (if provided)
        var eligible = allCards

        if let preset = preset {
            // Filter by tenses
            eligible = eligible.filter { preset.tenses.contains($0.tense) }

            // Filter by verbs (if specified)
            if let verbs = preset.verbs {
                eligible = eligible.filter { verbs.contains($0.verbId) }
            }
        }

        // 2. Split into due cards and new cards
        var dueCards: [ConjugationCard] = []
        var newCards: [ConjugationCard] = []

        for card in eligible {
            if let record = practiceRecords[card.id] {
                if record.isDue {
                    dueCards.append(card)
                }
                // Skip not-due cards
            } else {
                newCards.append(card)
            }
        }

        // 3. Sort due cards by oldest first (nextDueDate ascending)
        dueCards.sort { card1, card2 in
            let date1 = practiceRecords[card1.id]?.nextDueDate ?? Date()
            let date2 = practiceRecords[card2.id]?.nextDueDate ?? Date()
            return date1 < date2
        }

        // 4. Take up to maxCards due cards
        var session = Array(dueCards.prefix(maxCards))

        // 5. Fill remaining slots with shuffled new cards
        let remainingSlots = maxCards - session.count
        if remainingSlots > 0 {
            let shuffledNewCards = newCards.shuffled()
            session.append(contentsOf: shuffledNewCards.prefix(remainingSlots))
        }

        return session
    }
}
