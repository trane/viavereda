import Testing
import Foundation
@testable import ViaVeredaCore

@Suite("VocabCardSelector Tests")
struct VocabCardSelectorTests {

    // MARK: - Test Helpers

    func makeTestCard(
        id: String,
        baseWord: String,
        gender: Gender = .masculine,
        level: CEFRLevel = .a1
    ) -> VocabCard {
        VocabCard(
            id: id,
            baseWord: baseWord,
            gender: gender,
            cefrLevel: level,
            meanings: [VocabMeaning(english: "meaning", cefrLevel: level)]
        )
    }

    func makeTestCards(count: Int, level: CEFRLevel = .a1) -> [VocabCard] {
        (0..<count).map { i in
            makeTestCard(id: "card\(i)", baseWord: "palavra\(i)", level: level)
        }
    }

    func makeDueRecord(for cardId: String) -> PracticeRecord {
        var record = PracticeRecord(cardId: cardId, cardType: .vocabulary)
        record.nextDueDate = Date().addingTimeInterval(-86400) // Due yesterday
        record.interval = 1
        record.repetitions = 1
        return record
    }

    func makeNotDueRecord(for cardId: String) -> PracticeRecord {
        var record = PracticeRecord(cardId: cardId, cardType: .vocabulary)
        record.nextDueDate = Date().addingTimeInterval(86400 * 7) // Due in a week
        record.interval = 6
        record.repetitions = 2
        return record
    }

    func makeDueRecordWithDate(for cardId: String, dueDate: Date) -> PracticeRecord {
        var record = PracticeRecord(cardId: cardId, cardType: .vocabulary)
        record.nextDueDate = dueDate
        record.interval = 1
        record.repetitions = 1
        return record
    }

    // MARK: - Filter by Level Tests

    @Test("filterByLevels returns only cards matching levels")
    func filterByLevelsReturnsMatchingCards() {
        let cards = [
            makeTestCard(id: "a1-card", baseWord: "casa", level: .a1),
            makeTestCard(id: "a2-card", baseWord: "mesa", level: .a2),
            makeTestCard(id: "b1-card", baseWord: "janela", level: .b1)
        ]
        let selector = VocabCardSelector(cards: cards, records: [:])

        let filtered = selector.filterByLevels([.a1, .a2])

        #expect(filtered.count == 2)
        #expect(filtered.contains { $0.id == "a1-card" })
        #expect(filtered.contains { $0.id == "a2-card" })
        #expect(!filtered.contains { $0.id == "b1-card" })
    }

    @Test("filterByLevels with empty levels returns no cards")
    func filterByLevelsEmptyReturnsNoCards() {
        let cards = makeTestCards(count: 5)
        let selector = VocabCardSelector(cards: cards, records: [:])

        let filtered = selector.filterByLevels([])

        #expect(filtered.isEmpty)
    }

    // MARK: - CEFR Tier Deduplication Tests

    @Test("deduplicateByTier keeps highest tier matching level")
    func deduplicateByTierKeepsHighestMatching() {
        let cards = [
            makeTestCard(id: "vocab-bota-f-a1", baseWord: "bota", gender: .feminine, level: .a1),
            makeTestCard(id: "vocab-bota-f-b2", baseWord: "bota", gender: .feminine, level: .b2)
        ]
        let selector = VocabCardSelector(cards: cards, records: [:])

        // User at B2 level
        let deduplicated = selector.deduplicateByTier([.a1, .a2, .b1, .b2])

        #expect(deduplicated.count == 1)
        #expect(deduplicated[0].id == "vocab-bota-f-b2")
    }

    @Test("deduplicateByTier falls back to lower tier when higher not available")
    func deduplicateByTierFallsBackToLower() {
        let cards = [
            makeTestCard(id: "vocab-bota-f-a1", baseWord: "bota", gender: .feminine, level: .a1),
            makeTestCard(id: "vocab-bota-f-b2", baseWord: "bota", gender: .feminine, level: .b2)
        ]
        let selector = VocabCardSelector(cards: cards, records: [:])

        // User at A1 level only
        let deduplicated = selector.deduplicateByTier([.a1])

        #expect(deduplicated.count == 1)
        #expect(deduplicated[0].id == "vocab-bota-f-a1")
    }

    @Test("deduplicateByTier keeps separate cards for different genders")
    func deduplicateByTierKeepsDifferentGenders() {
        let cards = [
            makeTestCard(id: "vocab-capital-f-a1", baseWord: "capital", gender: .feminine, level: .a1),
            makeTestCard(id: "vocab-capital-m-a1", baseWord: "capital", gender: .masculine, level: .a1)
        ]
        let selector = VocabCardSelector(cards: cards, records: [:])

        let deduplicated = selector.deduplicateByTier([.a1])

        #expect(deduplicated.count == 2)
        #expect(deduplicated.contains { $0.id == "vocab-capital-f-a1" })
        #expect(deduplicated.contains { $0.id == "vocab-capital-m-a1" })
    }

    @Test("deduplicateByTier returns empty when no cards match levels")
    func deduplicateByTierEmptyWhenNoMatch() {
        let cards = [
            makeTestCard(id: "vocab-bota-f-b2", baseWord: "bota", gender: .feminine, level: .b2)
        ]
        let selector = VocabCardSelector(cards: cards, records: [:])

        // User only at A1 level
        let deduplicated = selector.deduplicateByTier([.a1])

        #expect(deduplicated.isEmpty)
    }

    // MARK: - Select for Session Tests

    @Test("selectForSession prioritizes due cards")
    func selectForSessionPrioritizesDueCards() {
        let cards = makeTestCards(count: 5)
        let records: [String: PracticeRecord] = [
            "card0": makeDueRecord(for: "card0"),
            "card1": makeDueRecord(for: "card1"),
            "card2": makeNotDueRecord(for: "card2")
        ]
        let selector = VocabCardSelector(cards: cards, records: records)

        let session = selector.selectForSession(levels: [.a1], maxCards: 3, maxNewCards: 1)

        // Should get 2 due cards + 1 new card (card3 or card4)
        #expect(session.count == 3)
        #expect(session.contains { $0.id == "card0" })
        #expect(session.contains { $0.id == "card1" })
        // Should not include not-due card
        #expect(!session.contains { $0.id == "card2" })
    }

    @Test("selectForSession limits new cards")
    func selectForSessionLimitsNewCards() {
        let cards = makeTestCards(count: 10)
        let selector = VocabCardSelector(cards: cards, records: [:])

        let session = selector.selectForSession(levels: [.a1], maxCards: 20, maxNewCards: 3)

        #expect(session.count == 3)
    }

    @Test("selectForSession respects maxCards total limit")
    func selectForSessionRespectsMaxCards() {
        let cards = makeTestCards(count: 10)
        var records: [String: PracticeRecord] = [:]
        // Make all cards due
        for card in cards {
            records[card.id] = makeDueRecord(for: card.id)
        }
        let selector = VocabCardSelector(cards: cards, records: records)

        let session = selector.selectForSession(levels: [.a1], maxCards: 5, maxNewCards: 3)

        #expect(session.count == 5)
    }

    @Test("selectForSession returns empty for no matching levels")
    func selectForSessionEmptyForNoMatchingLevels() {
        let cards = makeTestCards(count: 5, level: .a1)
        let selector = VocabCardSelector(cards: cards, records: [:])

        let session = selector.selectForSession(levels: [.b2], maxCards: 10, maxNewCards: 5)

        #expect(session.isEmpty)
    }

    @Test("selectForSession fills with new cards when few due")
    func selectForSessionFillsWithNewCards() {
        let cards = makeTestCards(count: 5)
        let records: [String: PracticeRecord] = [
            "card0": makeDueRecord(for: "card0")
        ]
        let selector = VocabCardSelector(cards: cards, records: records)

        let session = selector.selectForSession(levels: [.a1], maxCards: 10, maxNewCards: 3)

        // 1 due + 3 new = 4 total
        #expect(session.count == 4)
        #expect(session[0].id == "card0") // Due card first
    }

    @Test("selectForSession sorts due cards by oldest first")
    func selectForSessionSortsDueCardsByOldest() {
        let cards = makeTestCards(count: 4)
        let now = Date()
        let records: [String: PracticeRecord] = [
            "card0": makeDueRecordWithDate(for: "card0", dueDate: now.addingTimeInterval(-86400 * 1)),  // 1 day ago
            "card1": makeDueRecordWithDate(for: "card1", dueDate: now.addingTimeInterval(-86400 * 5)),  // 5 days ago (oldest)
            "card2": makeDueRecordWithDate(for: "card2", dueDate: now.addingTimeInterval(-86400 * 3)),  // 3 days ago
            "card3": makeDueRecordWithDate(for: "card3", dueDate: now.addingTimeInterval(-86400 * 2))   // 2 days ago
        ]
        let selector = VocabCardSelector(cards: cards, records: records)

        let session = selector.selectForSession(levels: [.a1], maxCards: 4, maxNewCards: 0)

        // Should be sorted by oldest due date first
        #expect(session.count == 4)
        #expect(session[0].id == "card1") // 5 days ago (oldest)
        #expect(session[1].id == "card2") // 3 days ago
        #expect(session[2].id == "card3") // 2 days ago
        #expect(session[3].id == "card0") // 1 day ago (newest)
    }

    // MARK: - Base-Word Grouping Tests

    @Test("selectForSession groups cards by base word when one is due")
    func selectForSessionGroupsByBaseWord() {
        let cards = [
            makeTestCard(id: "vocab-capital-f-a1", baseWord: "capital", gender: .feminine, level: .a1),
            makeTestCard(id: "vocab-capital-m-a1", baseWord: "capital", gender: .masculine, level: .a1),
            makeTestCard(id: "vocab-casa-f-a1", baseWord: "casa", gender: .feminine, level: .a1)
        ]
        // Only feminine "capital" is due
        let records: [String: PracticeRecord] = [
            "vocab-capital-f-a1": makeDueRecord(for: "vocab-capital-f-a1")
        ]
        let selector = VocabCardSelector(cards: cards, records: records)

        let session = selector.selectForSession(levels: [.a1], maxCards: 10, maxNewCards: 0)

        // Should include both capital cards (grouped by base word)
        #expect(session.count == 2)
        #expect(session.contains { $0.id == "vocab-capital-f-a1" })
        #expect(session.contains { $0.id == "vocab-capital-m-a1" })
        // Should NOT include casa (different base word, not due)
        #expect(!session.contains { $0.id == "vocab-casa-f-a1" })
    }

    @Test("selectForSession pulls companion cards even when not due")
    func selectForSessionPullsCompanionCards() {
        let cards = [
            makeTestCard(id: "vocab-capital-f-a1", baseWord: "capital", gender: .feminine, level: .a1),
            makeTestCard(id: "vocab-capital-m-a1", baseWord: "capital", gender: .masculine, level: .a1)
        ]
        let now = Date()
        // Feminine is due, masculine is not due (future date)
        let records: [String: PracticeRecord] = [
            "vocab-capital-f-a1": makeDueRecordWithDate(for: "vocab-capital-f-a1", dueDate: now.addingTimeInterval(-86400)),
            "vocab-capital-m-a1": makeNotDueRecord(for: "vocab-capital-m-a1")
        ]
        let selector = VocabCardSelector(cards: cards, records: records)

        let session = selector.selectForSession(levels: [.a1], maxCards: 10, maxNewCards: 0)

        // Both should be included due to base-word grouping
        #expect(session.count == 2)
        #expect(session.contains { $0.id == "vocab-capital-f-a1" })
        #expect(session.contains { $0.id == "vocab-capital-m-a1" })
    }

    // MARK: - Priority Boost Tests

    @Test("selectForSession gives priority boost to cards with prior base word records")
    func selectForSessionPriorityBoost() {
        // Card at B2 level, but user has prior record at A1 level for same base word
        let cards = [
            makeTestCard(id: "vocab-bota-f-b2", baseWord: "bota", gender: .feminine, level: .b2),
            makeTestCard(id: "vocab-casa-f-b2", baseWord: "casa", gender: .feminine, level: .b2)
        ]
        // Prior record exists for bota at A1 (simulates CEFR level increase)
        let records: [String: PracticeRecord] = [
            "vocab-bota-f-a1": makeNotDueRecord(for: "vocab-bota-f-a1")
        ]
        let selector = VocabCardSelector(cards: cards, records: records)

        // Request 1 new card max - priority boost should take precedence
        let session = selector.selectForSession(levels: [.b2], maxCards: 2, maxNewCards: 1)

        // bota should be included (priority boost) + casa as new card
        #expect(session.count == 2)
        #expect(session.contains { $0.id == "vocab-bota-f-b2" })
        #expect(session.contains { $0.id == "vocab-casa-f-b2" })
    }

    @Test("selectForSession priority boost cards appear before new cards")
    func selectForSessionPriorityBoostBeforeNew() {
        let cards = [
            makeTestCard(id: "vocab-bota-f-a1", baseWord: "bota", gender: .feminine, level: .a1),
            makeTestCard(id: "vocab-casa-f-a1", baseWord: "casa", gender: .feminine, level: .a1),
            makeTestCard(id: "vocab-mesa-f-a1", baseWord: "mesa", gender: .feminine, level: .a1)
        ]
        // Prior record exists for bota (simulates it was practiced before)
        let records: [String: PracticeRecord] = [
            "vocab-bota-f-a2": makeNotDueRecord(for: "vocab-bota-f-a2") // Different tier, same base word
        ]
        let selector = VocabCardSelector(cards: cards, records: records)

        // Only allow 1 new card, but have 2 cards without records
        let session = selector.selectForSession(levels: [.a1], maxCards: 2, maxNewCards: 1)

        // bota gets priority boost, then 1 new card
        #expect(session.count == 2)
        #expect(session.contains { $0.id == "vocab-bota-f-a1" }) // Priority boost
    }

    // MARK: - Get Due Cards Tests

    @Test("getDueCards returns only due cards")
    func getDueCardsReturnsOnlyDue() {
        let cards = makeTestCards(count: 4)
        let records: [String: PracticeRecord] = [
            "card0": makeDueRecord(for: "card0"),
            "card1": makeNotDueRecord(for: "card1"),
            "card2": makeDueRecord(for: "card2")
        ]
        let selector = VocabCardSelector(cards: cards, records: records)

        let dueCards = selector.getDueCards()

        #expect(dueCards.count == 2)
        #expect(dueCards.contains { $0.id == "card0" })
        #expect(dueCards.contains { $0.id == "card2" })
    }

    @Test("getDueCards excludes new cards")
    func getDueCardsExcludesNewCards() {
        let cards = makeTestCards(count: 3)
        let selector = VocabCardSelector(cards: cards, records: [:])

        let dueCards = selector.getDueCards()

        #expect(dueCards.isEmpty)
    }

    // MARK: - Get New Cards Tests

    @Test("getNewCards returns only cards without records")
    func getNewCardsReturnsOnlyNew() {
        let cards = makeTestCards(count: 5)
        let records: [String: PracticeRecord] = [
            "card0": makeDueRecord(for: "card0"),
            "card1": makeNotDueRecord(for: "card1")
        ]
        let selector = VocabCardSelector(cards: cards, records: records)

        let newCards = selector.getNewCards()

        #expect(newCards.count == 3)
        #expect(newCards.contains { $0.id == "card2" })
        #expect(newCards.contains { $0.id == "card3" })
        #expect(newCards.contains { $0.id == "card4" })
    }

    @Test("getNewCards returns all cards when no records exist")
    func getNewCardsReturnsAllWhenNoRecords() {
        let cards = makeTestCards(count: 5)
        let selector = VocabCardSelector(cards: cards, records: [:])

        let newCards = selector.getNewCards()

        #expect(newCards.count == 5)
    }

    // MARK: - Get Card Counts Tests

    @Test("getCardCounts returns correct counts")
    func getCardCountsReturnsCorrectCounts() {
        let cards = makeTestCards(count: 6)
        let records: [String: PracticeRecord] = [
            "card0": makeDueRecord(for: "card0"),
            "card1": makeDueRecord(for: "card1"),
            "card2": makeNotDueRecord(for: "card2")
        ]
        let selector = VocabCardSelector(cards: cards, records: records)

        let counts = selector.getCardCounts()

        #expect(counts.due == 2)
        #expect(counts.new == 3)
        #expect(counts.learning == 1)
    }

    @Test("getCardCounts with all new cards")
    func getCardCountsAllNew() {
        let cards = makeTestCards(count: 5)
        let selector = VocabCardSelector(cards: cards, records: [:])

        let counts = selector.getCardCounts()

        #expect(counts.due == 0)
        #expect(counts.new == 5)
        #expect(counts.learning == 0)
    }

    @Test("getCardCounts with empty cards")
    func getCardCountsEmpty() {
        let selector = VocabCardSelector(cards: [], records: [:])

        let counts = selector.getCardCounts()

        #expect(counts.due == 0)
        #expect(counts.new == 0)
        #expect(counts.learning == 0)
    }

    // MARK: - CEFR Integration Tests

    @Test("selectForSession deduplicates before selection")
    func selectForSessionDeduplicatesBeforeSelection() {
        // Two tiers of the same word
        let cards = [
            makeTestCard(id: "vocab-bota-f-a1", baseWord: "bota", gender: .feminine, level: .a1),
            makeTestCard(id: "vocab-bota-f-b2", baseWord: "bota", gender: .feminine, level: .b2)
        ]
        let selector = VocabCardSelector(cards: cards, records: [:])

        // At B2 level, should only see B2 card
        let session = selector.selectForSession(levels: [.a1, .a2, .b1, .b2], maxCards: 10, maxNewCards: 5)

        #expect(session.count == 1)
        #expect(session[0].id == "vocab-bota-f-b2")
    }

    @Test("selectForSession handles mixed tiers correctly")
    func selectForSessionHandlesMixedTiers() {
        let cards = [
            makeTestCard(id: "vocab-bota-f-a1", baseWord: "bota", gender: .feminine, level: .a1),
            makeTestCard(id: "vocab-bota-f-b2", baseWord: "bota", gender: .feminine, level: .b2),
            makeTestCard(id: "vocab-casa-f-a1", baseWord: "casa", gender: .feminine, level: .a1)
        ]
        let selector = VocabCardSelector(cards: cards, records: [:])

        // User at A2 level - should get A1 bota (highest matching) and A1 casa
        let session = selector.selectForSession(levels: [.a1, .a2], maxCards: 10, maxNewCards: 5)

        #expect(session.count == 2)
        #expect(session.contains { $0.id == "vocab-bota-f-a1" })
        #expect(session.contains { $0.id == "vocab-casa-f-a1" })
        #expect(!session.contains { $0.id == "vocab-bota-f-b2" }) // B2 excluded
    }
}
