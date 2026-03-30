import Foundation

/// Selects vocabulary cards for practice sessions based on SM2 scheduling.
///
/// Uses practice records to prioritize due cards and limit new card introduction,
/// following spaced repetition principles to optimize learning.
///
/// Key features:
/// - **CEFR tier deduplication**: For each base word + gender, selects only the highest tier card
///   matching the user's level (e.g., at B2, selects vocab-bota-f-b2 not vocab-bota-f-a1)
/// - **Priority boost**: When a card has a higher CEFR tier but prior records exist for the same
///   base word at a lower tier, the card is treated as "due" rather than "new"
/// - **Base-word grouping**: When any card for a base word is due, all cards for that base word
///   (including different gender variants) are included in the session
public struct VocabCardSelector {
    private let cards: [VocabCard]
    private let records: [String: PracticeRecord]

    public init(cards: [VocabCard], records: [String: PracticeRecord]) {
        self.cards = cards
        self.records = records
    }

    /// Filters cards by CEFR levels.
    ///
    /// - Parameter levels: The set of CEFR levels to include
    /// - Returns: Cards matching the specified levels
    public func filterByLevels(_ levels: Set<CEFRLevel>) -> [VocabCard] {
        cards.filter { levels.contains($0.cefrLevel) }
    }

    /// Deduplicates cards by base word and gender, keeping only the highest CEFR tier
    /// that matches the user's level.
    ///
    /// For example, if the user is at B2 and there are cards:
    /// - vocab-bota-f-a1 (CEFR A1)
    /// - vocab-bota-f-b2 (CEFR B2)
    ///
    /// Only vocab-bota-f-b2 is returned because it's the highest tier at or below B2.
    ///
    /// - Parameter levels: The set of CEFR levels the user has enabled
    /// - Returns: Deduplicated cards with highest applicable tier per base word + gender
    public func deduplicateByTier(_ levels: Set<CEFRLevel>) -> [VocabCard] {
        // Group by base word + gender
        var groups: [String: [VocabCard]] = [:]
        for card in cards {
            let key = "\(card.baseWord)-\(card.gender.rawValue)"
            groups[key, default: []].append(card)
        }

        // For each group, find the highest-tier card that matches user's levels
        var result: [VocabCard] = []
        for (_, cardsInGroup) in groups {
            // Filter to cards matching user's levels
            let eligible = cardsInGroup.filter { levels.contains($0.cefrLevel) }

            // Find the highest tier card
            if let highestTier = eligible.max(by: { $0.cefrLevel < $1.cefrLevel }) {
                result.append(highestTier)
            }
        }

        return result
    }

    /// Selects vocabulary cards for a session based on SM2 scheduling.
    ///
    /// Priority order:
    /// 1. Due cards (sorted by oldest first - cards waiting longest)
    /// 2. Priority-boosted cards (new cards that have prior records at lower CEFR tiers)
    /// 3. New cards (shuffled for variety, up to maxNewCards)
    ///
    /// When any card for a base word is due, all cards for that base word are included.
    ///
    /// - Parameters:
    ///   - levels: CEFR levels to include
    ///   - maxCards: Maximum total cards to return
    ///   - maxNewCards: Maximum new cards to include
    /// - Returns: Array of vocabulary cards for the session
    public func selectForSession(
        levels: Set<CEFRLevel>,
        maxCards: Int,
        maxNewCards: Int
    ) -> [VocabCard] {
        // Step 1: Deduplicate by tier (highest matching tier per base word + gender)
        let deduplicated = deduplicateByTier(levels)

        // Step 2: Categorize cards
        var dueCards: [VocabCard] = []
        var priorityBoostCards: [VocabCard] = []
        var newCards: [VocabCard] = []

        for card in deduplicated {
            if let record = records[card.id] {
                if record.isDue {
                    dueCards.append(card)
                }
                // Skip not-due cards with existing records
            } else {
                // No record for this card - check for priority boost
                if hasPriorRecordForBaseWord(card) {
                    priorityBoostCards.append(card)
                } else {
                    newCards.append(card)
                }
            }
        }

        // Step 3: Collect base words that have due cards
        let dueBaseWords = Set(dueCards.map { $0.baseWord })

        // Step 4: Pull in all cards for base words that have due cards (base-word grouping)
        var groupedCards: [VocabCard] = dueCards

        // Add other cards that share a base word with due cards
        for card in deduplicated where dueBaseWords.contains(card.baseWord) {
            if !groupedCards.contains(where: { $0.id == card.id }) {
                groupedCards.append(card)
            }
        }

        // Step 5: Sort due/grouped cards by oldest first
        groupedCards.sort { card1, card2 in
            let date1 = records[card1.id]?.nextDueDate ?? Date.distantFuture
            let date2 = records[card2.id]?.nextDueDate ?? Date.distantFuture
            return date1 < date2
        }

        // Step 6: Build session
        var session: [VocabCard] = []

        // Add grouped cards (due cards + their base word companions)
        session.append(contentsOf: groupedCards.prefix(maxCards))

        // Add priority boost cards (treated like due cards - not counted toward new card limit)
        // Filter out cards already added via base-word grouping
        let remainingSlotsForBoost = maxCards - session.count
        if remainingSlotsForBoost > 0 {
            let sessionIds = Set(session.map { $0.id })
            let remainingBoostCards = priorityBoostCards.filter { !sessionIds.contains($0.id) }
            session.append(contentsOf: remainingBoostCards.prefix(remainingSlotsForBoost))
        }

        // Fill remaining slots with shuffled new cards
        let remainingSlots = maxCards - session.count
        if remainingSlots > 0 {
            let shuffledNewCards = newCards.shuffled()
            let newCardLimit = min(maxNewCards, remainingSlots)
            session.append(contentsOf: shuffledNewCards.prefix(newCardLimit))
        }

        return session
    }

    /// Returns all due vocabulary cards.
    ///
    /// - Returns: Array of vocabulary cards that are currently due for review
    public func getDueCards() -> [VocabCard] {
        cards.filter { card in
            guard let record = records[card.id] else { return false }
            return record.isDue
        }
    }

    /// Returns all new vocabulary cards (cards without practice records).
    ///
    /// - Returns: Array of vocabulary cards that have never been practiced
    public func getNewCards() -> [VocabCard] {
        cards.filter { records[$0.id] == nil }
    }

    /// Returns the count of cards by their learning status.
    ///
    /// - Returns: Tuple with (dueCount, newCount, learningCount)
    public func getCardCounts() -> (due: Int, new: Int, learning: Int) {
        var dueCount = 0
        var newCount = 0
        var learningCount = 0

        for card in cards {
            if let record = records[card.id] {
                if record.isDue {
                    dueCount += 1
                } else {
                    learningCount += 1
                }
            } else {
                newCount += 1
            }
        }

        return (dueCount, newCount, learningCount)
    }

    // MARK: - Private Helpers

    /// Checks if there's a prior practice record for any card with the same base word.
    ///
    /// This is used for priority boost: when a user moves to a higher CEFR level,
    /// cards they've practiced at lower tiers should get priority since they'll
    /// have new meanings unlocked.
    ///
    /// - Parameter card: The vocabulary card to check
    /// - Returns: True if any card with the same base word has a practice record
    private func hasPriorRecordForBaseWord(_ card: VocabCard) -> Bool {
        // Look for any record that matches this base word (any gender, any tier)
        for (cardId, _) in records {
            // Card IDs follow format: vocab-baseWord-gender-level
            // We check if the record's base word matches
            if cardIdMatchesBaseWord(cardId, baseWord: card.baseWord) {
                return true
            }
        }
        return false
    }

    /// Checks if a card ID matches a given base word.
    ///
    /// Card IDs follow the format: vocab-{baseWord}-{gender}-{level}
    /// e.g., "vocab-casa-f-a1", "vocab-capital-m-b2"
    ///
    /// - Parameters:
    ///   - cardId: The card ID to check
    ///   - baseWord: The base word to match
    /// - Returns: True if the card ID contains the base word
    private func cardIdMatchesBaseWord(_ cardId: String, baseWord: String) -> Bool {
        // Expected format: vocab-{baseWord}-{gender}-{level}
        let prefix = "vocab-\(baseWord)-"
        return cardId.hasPrefix(prefix)
    }
}
