import Foundation

public struct GenericCardSelector<C: Card> {
    private let cards: [C]
    private let records: [String: PracticeRecord]

    public init(cards: [C], records: [String: PracticeRecord]) {
        self.cards = cards
        self.records = records
    }

    public func filterByLevels(_ levels: Set<CEFRLevel>) -> [C] {
        cards.filter { levels.contains($0.cefrLevel) }
    }

    public func filterByTenses(_ tenses: Set<Tense>) -> [C] {
        cards.filter { card in
            guard let conjugationCard = card as? ConjugationCard else {
                return true // Non-conjugation cards pass through
            }
            return tenses.contains(conjugationCard.tense)
        }
    }

    public func selectForSession(
        levels: Set<CEFRLevel>,
        tenses: Set<Tense>,
        maxCards: Int,
        maxNewCards: Int
    ) -> [C] {
        // Filter by level and tense
        let eligible = cards
            .filter { levels.contains($0.cefrLevel) }
            .filter { card in
                guard let conjugationCard = card as? ConjugationCard else { return true }
                return tenses.contains(conjugationCard.tense)
            }

        // Separate due, not due, and new
        var dueCards: [C] = []
        var newCards: [C] = []

        for card in eligible {
            if let record = records[card.id] {
                if record.isDue {
                    dueCards.append(card)
                }
                // Skip not-due cards
            } else {
                newCards.append(card)
            }
        }

        // Build session: due cards first, then new cards up to limit
        var session: [C] = []

        // Add all due cards (up to maxCards)
        session.append(contentsOf: dueCards.prefix(maxCards))

        // Add new cards (up to maxNewCards, respecting maxCards total)
        let remainingSlots = maxCards - session.count
        let newCardLimit = min(maxNewCards, remainingSlots)
        session.append(contentsOf: newCards.prefix(newCardLimit))

        return session
    }
}
