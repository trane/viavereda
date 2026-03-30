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
        let totalStart = CFAbsoluteTimeGetCurrent()

        // 1. Filter by preset (if provided)
        let filterStart = CFAbsoluteTimeGetCurrent()
        var eligible = allCards

        if let preset = preset {
            // Filter by tenses
            eligible = eligible.filter { preset.tenses.contains($0.tense) }

            // Filter by verbs (if specified)
            if let verbs = preset.verbs {
                eligible = eligible.filter { verbs.contains($0.verbId) }
            }
        }
        let filterTime = (CFAbsoluteTimeGetCurrent() - filterStart) * 1000
        print("⏱️ [CardSelector] Preset filtering: \(String(format: "%.2f", filterTime))ms (\(allCards.count) → \(eligible.count) cards)")

        // 2. Split into due cards and new cards
        let splitStart = CFAbsoluteTimeGetCurrent()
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
        let splitTime = (CFAbsoluteTimeGetCurrent() - splitStart) * 1000
        print("⏱️ [CardSelector] Due/new split: \(String(format: "%.2f", splitTime))ms (\(dueCards.count) due, \(newCards.count) new)")

        // 3. Sort due cards by oldest first (nextDueDate ascending)
        let sortStart = CFAbsoluteTimeGetCurrent()
        dueCards.sort { card1, card2 in
            let date1 = practiceRecords[card1.id]?.nextDueDate ?? Date()
            let date2 = practiceRecords[card2.id]?.nextDueDate ?? Date()
            return date1 < date2
        }
        let sortTime = (CFAbsoluteTimeGetCurrent() - sortStart) * 1000
        print("⏱️ [CardSelector] Due card sorting: \(String(format: "%.2f", sortTime))ms")

        // 4. Take up to maxCards due cards
        var session = Array(dueCards.prefix(maxCards))

        // 5. Fill remaining slots with shuffled new cards
        let shuffleStart = CFAbsoluteTimeGetCurrent()
        let remainingSlots = maxCards - session.count
        if remainingSlots > 0 {
            let shuffledNewCards = newCards.shuffled()
            session.append(contentsOf: shuffledNewCards.prefix(remainingSlots))
        }
        let shuffleTime = (CFAbsoluteTimeGetCurrent() - shuffleStart) * 1000
        print("⏱️ [CardSelector] Shuffle & fill: \(String(format: "%.2f", shuffleTime))ms")

        let totalTime = (CFAbsoluteTimeGetCurrent() - totalStart) * 1000
        print("⏱️ [CardSelector] TOTAL selectCardsForSession: \(String(format: "%.2f", totalTime))ms → \(session.count) cards selected")

        return session
    }
}
