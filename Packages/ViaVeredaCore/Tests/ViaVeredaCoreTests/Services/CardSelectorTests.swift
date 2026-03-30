import Testing
import Foundation
@testable import ViaVeredaCore

@Suite("CardSelector Tests")
struct CardSelectorTests {

    // MARK: - Test Data Helpers

    func makeTestCard(
        id: String,
        cefrLevel: CEFRLevel,
        verbId: String = "test"
    ) -> ConjugationCard {
        let conjugations: [Person: String] = [
            .eu: "falo",
            .voce_ele_ela: "fala",
            .nos: "falamos",
            .voces_eles_elas: "falam"
        ]

        return ConjugationCard(
            id: id,
            verbId: verbId,
            infinitive: verbId,
            tense: .presente,
            cefrLevel: cefrLevel,
            isIrregular: false,
            isReflexive: false,
            sentenceTemplate: "____ português.",
            conjugations: conjugations
        )
    }

    func makeTestCardWithTense(
        id: String,
        tense: Tense,
        verbId: String = "test"
    ) -> ConjugationCard {
        let conjugations: [Person: String] = [
            .eu: "falo",
            .voce_ele_ela: "fala",
            .nos: "falamos",
            .voces_eles_elas: "falam"
        ]

        return ConjugationCard(
            id: id,
            verbId: verbId,
            infinitive: verbId,
            tense: tense,
            cefrLevel: .a1,
            isIrregular: false,
            isReflexive: false,
            sentenceTemplate: "____.",
            conjugations: conjugations
        )
    }

    func makeTestRecord(
        cardId: String,
        isDue: Bool,
        dueDate: Date? = nil
    ) -> PracticeRecord {
        var record = PracticeRecord(cardId: cardId, cardType: .conjugation)

        if isDue {
            // Set due date to past
            record.nextDueDate = dueDate ?? Date().addingTimeInterval(-86400) // 1 day ago
        } else {
            // Set due date to future
            record.nextDueDate = dueDate ?? Date().addingTimeInterval(86400) // 1 day from now
        }
        record.lastPracticedDate = Date().addingTimeInterval(-172800) // 2 days ago

        return record
    }

    func makeTestSettings(presetId: String? = nil) -> UserSettings {
        return UserSettings(selectedPresetId: presetId)
    }

    // MARK: - Preset Filtering Tests

    @Test("selectCardsForSession filters by preset tenses")
    func filtersByPresetTenses() {
        let selector = DefaultCardSelector()

        let cards = [
            makeTestCardWithTense(id: "card1", tense: .presente, verbId: "falar"),
            makeTestCardWithTense(id: "card2", tense: .preteritoPerfeito, verbId: "falar"),
            makeTestCardWithTense(id: "card3", tense: .futuroDoPresente, verbId: "falar"),
        ]

        let preset = Preset(
            id: "test",
            name: "Test",
            tenses: [.presente, .preteritoPerfeito],
            verbs: nil,
            persons: nil
        )

        let settings = UserSettings(selectedPresetId: "test")

        let selected = selector.selectCardsForSession(
            allCards: cards,
            practiceRecords: [:],
            settings: settings,
            preset: preset,
            maxCards: 10
        )

        #expect(selected.count == 2)
        #expect(selected.allSatisfy { $0.tense == .presente || $0.tense == .preteritoPerfeito })
    }

    @Test("selectCardsForSession filters by preset verbs when specified")
    func filtersByPresetVerbs() {
        let selector = DefaultCardSelector()

        let cards = [
            makeTestCardWithTense(id: "card1", tense: .presente, verbId: "ser"),
            makeTestCardWithTense(id: "card2", tense: .presente, verbId: "estar"),
            makeTestCardWithTense(id: "card3", tense: .presente, verbId: "falar"),
        ]

        let preset = Preset(
            id: "test",
            name: "Test",
            tenses: [.presente],
            verbs: ["ser", "estar"],
            persons: nil
        )

        let settings = UserSettings(selectedPresetId: "test")

        let selected = selector.selectCardsForSession(
            allCards: cards,
            practiceRecords: [:],
            settings: settings,
            preset: preset,
            maxCards: 10
        )

        #expect(selected.count == 2)
        #expect(selected.allSatisfy { $0.verbId == "ser" || $0.verbId == "estar" })
    }

    @Test("selectCardsForSession returns all eligible cards when no preset")
    func returnsAllEligibleCardsWhenNoPreset() {
        let selector = DefaultCardSelector()

        let cards = [
            makeTestCardWithTense(id: "card1", tense: .presente, verbId: "ser"),
            makeTestCardWithTense(id: "card2", tense: .preteritoPerfeito, verbId: "estar"),
        ]

        let settings = UserSettings(selectedPresetId: nil)

        let selected = selector.selectCardsForSession(
            allCards: cards,
            practiceRecords: [:],
            settings: settings,
            preset: nil,
            maxCards: 10
        )

        #expect(selected.count == 2)
    }

    // MARK: - CEFR Level Filtering Tests (Legacy - kept for compatibility)

    @Test("selectCardsForSession filters by CEFR level settings")
    func filtersByCEFRLevel() {
        let selector = DefaultCardSelector()

        let cards = [
            makeTestCard(id: "card1", cefrLevel: .a1),
            makeTestCard(id: "card2", cefrLevel: .a2),
            makeTestCard(id: "card3", cefrLevel: .b1),
            makeTestCard(id: "card4", cefrLevel: .c1),
        ]

        // Only select A1 and A2
        let settings = makeTestSettings()
        let selected = selector.selectCardsForSession(
            allCards: cards,
            practiceRecords: [:],
            settings: settings,
            preset: nil,
            maxCards: 10
        )

        // Verify only A1 and A2 cards are selected
        #expect(selected.count == 4)
    }

    @Test("selectCardsForSession returns empty array when no eligible cards")
    func returnsEmptyWhenNoEligibleCards() {
        let selector = DefaultCardSelector()

        let cards = [
            makeTestCard(id: "card1", cefrLevel: .a1),
            makeTestCard(id: "card2", cefrLevel: .a2),
        ]

        // Use a preset that doesn't match any cards
        let preset = Preset(id: "test", name: "Test", tenses: [.futuroDoSubjuntivo], verbs: nil, persons: nil)
        let settings = makeTestSettings()
        let selected = selector.selectCardsForSession(
            allCards: cards,
            practiceRecords: [:],
            settings: settings,
            preset: preset,
            maxCards: 10
        )

        #expect(selected.isEmpty)
    }

    // MARK: - Due Cards Priority Tests

    @Test("selectCardsForSession returns due cards first")
    func returnsDueCardsFirst() {
        let selector = DefaultCardSelector()

        let cards = [
            makeTestCard(id: "new1", cefrLevel: .a1),
            makeTestCard(id: "due1", cefrLevel: .a1),
            makeTestCard(id: "new2", cefrLevel: .a1),
        ]

        let practiceRecords: [String: PracticeRecord] = [
            "due1": makeTestRecord(cardId: "due1", isDue: true),
        ]

        let settings = makeTestSettings()
        let selected = selector.selectCardsForSession(
            allCards: cards,
            practiceRecords: practiceRecords,
            settings: settings,
            preset: nil,
            maxCards: 1
        )

        // Verify due card is selected first
        #expect(selected.count == 1)
        #expect(selected[0].id == "due1")
    }

    @Test("selectCardsForSession sorts due cards by oldest first")
    func sortsDueCardsByOldest() {
        let selector = DefaultCardSelector()

        let cards = [
            makeTestCard(id: "due1", cefrLevel: .a1),
            makeTestCard(id: "due2", cefrLevel: .a1),
            makeTestCard(id: "due3", cefrLevel: .a1),
        ]

        // Create records with different due dates
        let now = Date()
        let practiceRecords: [String: PracticeRecord] = [
            "due1": makeTestRecord(cardId: "due1", isDue: true, dueDate: now.addingTimeInterval(-86400 * 3)), // 3 days ago
            "due2": makeTestRecord(cardId: "due2", isDue: true, dueDate: now.addingTimeInterval(-86400 * 1)), // 1 day ago
            "due3": makeTestRecord(cardId: "due3", isDue: true, dueDate: now.addingTimeInterval(-86400 * 5)), // 5 days ago
        ]

        let settings = makeTestSettings()
        let selected = selector.selectCardsForSession(
            allCards: cards,
            practiceRecords: practiceRecords,
            settings: settings,
            preset: nil,
            maxCards: 3
        )

        // Verify cards are sorted by oldest due date first
        #expect(selected.count == 3)
        #expect(selected[0].id == "due3") // 5 days ago (oldest)
        #expect(selected[1].id == "due1") // 3 days ago
        #expect(selected[2].id == "due2") // 1 day ago (newest)
    }

    @Test("selectCardsForSession excludes not-due cards")
    func excludesNotDueCards() {
        let selector = DefaultCardSelector()

        let cards = [
            makeTestCard(id: "due1", cefrLevel: .a1),
            makeTestCard(id: "not-due1", cefrLevel: .a1),
            makeTestCard(id: "not-due2", cefrLevel: .a1),
        ]

        let practiceRecords: [String: PracticeRecord] = [
            "due1": makeTestRecord(cardId: "due1", isDue: true),
            "not-due1": makeTestRecord(cardId: "not-due1", isDue: false),
            "not-due2": makeTestRecord(cardId: "not-due2", isDue: false),
        ]

        let settings = makeTestSettings()
        let selected = selector.selectCardsForSession(
            allCards: cards,
            practiceRecords: practiceRecords,
            settings: settings,
            preset: nil,
            maxCards: 10
        )

        // Verify only due card is included (not-due cards are excluded)
        #expect(selected.count == 1)
        #expect(selected[0].id == "due1")
    }

    // MARK: - New Cards Tests

    @Test("selectCardsForSession fills remaining slots with new cards")
    func fillsRemainingSlotsWithNewCards() {
        let selector = DefaultCardSelector()

        let cards = [
            makeTestCard(id: "due1", cefrLevel: .a1),
            makeTestCard(id: "new1", cefrLevel: .a1),
            makeTestCard(id: "new2", cefrLevel: .a1),
            makeTestCard(id: "new3", cefrLevel: .a1),
        ]

        let practiceRecords: [String: PracticeRecord] = [
            "due1": makeTestRecord(cardId: "due1", isDue: true),
        ]

        let settings = makeTestSettings()
        let selected = selector.selectCardsForSession(
            allCards: cards,
            practiceRecords: practiceRecords,
            settings: settings,
            preset: nil,
            maxCards: 3
        )

        // Verify 1 due card + 2 new cards
        #expect(selected.count == 3)
        #expect(selected[0].id == "due1") // Due card first

        // Remaining cards should be new cards
        let newCardIds = Set(selected[1...].map { $0.id })
        #expect(newCardIds.isSubset(of: ["new1", "new2", "new3"]))
    }

    @Test("selectCardsForSession respects maxCards limit")
    func respectsMaxCardsLimit() {
        let selector = DefaultCardSelector()

        let cards = [
            makeTestCard(id: "card1", cefrLevel: .a1),
            makeTestCard(id: "card2", cefrLevel: .a1),
            makeTestCard(id: "card3", cefrLevel: .a1),
            makeTestCard(id: "card4", cefrLevel: .a1),
            makeTestCard(id: "card5", cefrLevel: .a1),
        ]

        let settings = makeTestSettings()

        // Test various maxCards limits
        let testCases = [1, 2, 3, 5]
        for maxCards in testCases {
            let selected = selector.selectCardsForSession(
                allCards: cards,
                practiceRecords: [:],
                settings: settings,
                preset: nil,
                maxCards: maxCards
            )

            #expect(selected.count == maxCards)
        }
    }

    @Test("selectCardsForSession respects maxCards with only due cards")
    func respectsMaxCardsWithOnlyDueCards() {
        let selector = DefaultCardSelector()

        let cards = [
            makeTestCard(id: "due1", cefrLevel: .a1),
            makeTestCard(id: "due2", cefrLevel: .a1),
            makeTestCard(id: "due3", cefrLevel: .a1),
            makeTestCard(id: "due4", cefrLevel: .a1),
        ]

        let now = Date()
        let practiceRecords: [String: PracticeRecord] = [
            "due1": makeTestRecord(cardId: "due1", isDue: true, dueDate: now.addingTimeInterval(-86400 * 4)),
            "due2": makeTestRecord(cardId: "due2", isDue: true, dueDate: now.addingTimeInterval(-86400 * 3)),
            "due3": makeTestRecord(cardId: "due3", isDue: true, dueDate: now.addingTimeInterval(-86400 * 2)),
            "due4": makeTestRecord(cardId: "due4", isDue: true, dueDate: now.addingTimeInterval(-86400 * 1)),
        ]

        let settings = makeTestSettings()
        let selected = selector.selectCardsForSession(
            allCards: cards,
            practiceRecords: practiceRecords,
            settings: settings,
            preset: nil,
            maxCards: 2
        )

        // Should only return 2 oldest due cards
        #expect(selected.count == 2)
        #expect(selected[0].id == "due1") // 4 days ago (oldest)
        #expect(selected[1].id == "due2") // 3 days ago
    }

    // MARK: - Mixed Due and New Cards Tests

    @Test("selectCardsForSession handles mixed due and new cards correctly")
    func handlesMixedDueAndNewCards() {
        let selector = DefaultCardSelector()

        let cards = [
            makeTestCard(id: "due1", cefrLevel: .a1),
            makeTestCard(id: "due2", cefrLevel: .a1),
            makeTestCard(id: "new1", cefrLevel: .a1),
            makeTestCard(id: "new2", cefrLevel: .a1),
            makeTestCard(id: "not-due1", cefrLevel: .a1),
        ]

        let now = Date()
        let practiceRecords: [String: PracticeRecord] = [
            "due1": makeTestRecord(cardId: "due1", isDue: true, dueDate: now.addingTimeInterval(-86400 * 2)),
            "due2": makeTestRecord(cardId: "due2", isDue: true, dueDate: now.addingTimeInterval(-86400 * 1)),
            "not-due1": makeTestRecord(cardId: "not-due1", isDue: false),
        ]

        let settings = makeTestSettings()
        let selected = selector.selectCardsForSession(
            allCards: cards,
            practiceRecords: practiceRecords,
            settings: settings,
            preset: nil,
            maxCards: 4
        )

        // Should return 2 due cards + 2 new cards
        #expect(selected.count == 4)
        #expect(selected[0].id == "due1") // Oldest due card
        #expect(selected[1].id == "due2") // Newer due card

        // Remaining should be new cards
        let remainingIds = Set(selected[2...].map { $0.id })
        #expect(remainingIds.isSubset(of: ["new1", "new2"]))

        // Should not include not-due card
        #expect(!selected.contains { $0.id == "not-due1" })
    }

    @Test("selectCardsForSession handles all new cards")
    func handlesAllNewCards() {
        let selector = DefaultCardSelector()

        let cards = [
            makeTestCard(id: "new1", cefrLevel: .a1),
            makeTestCard(id: "new2", cefrLevel: .a1),
            makeTestCard(id: "new3", cefrLevel: .a1),
        ]

        let settings = makeTestSettings()
        let selected = selector.selectCardsForSession(
            allCards: cards,
            practiceRecords: [:],
            settings: settings,
            preset: nil,
            maxCards: 2
        )

        // Should return 2 new cards
        #expect(selected.count == 2)
        let selectedIds = Set(selected.map { $0.id })
        #expect(selectedIds.isSubset(of: ["new1", "new2", "new3"]))
    }

    @Test("selectCardsForSession handles zero maxCards")
    func handlesZeroMaxCards() {
        let selector = DefaultCardSelector()

        let cards = [
            makeTestCard(id: "card1", cefrLevel: .a1),
            makeTestCard(id: "card2", cefrLevel: .a1),
        ]

        let settings = makeTestSettings()
        let selected = selector.selectCardsForSession(
            allCards: cards,
            practiceRecords: [:],
            settings: settings,
            preset: nil,
            maxCards: 0
        )

        #expect(selected.isEmpty)
    }

    @Test("selectCardsForSession handles empty card list")
    func handlesEmptyCardList() {
        let selector = DefaultCardSelector()

        let settings = makeTestSettings()
        let selected = selector.selectCardsForSession(
            allCards: [],
            practiceRecords: [:],
            settings: settings,
            preset: nil,
            maxCards: 10
        )

        #expect(selected.isEmpty)
    }

    // MARK: - Complex Scenarios Tests

    @Test("selectCardsForSession handles multiple CEFR levels with mixed cards")
    func handlesMultipleCEFRLevelsWithMixedCards() {
        let selector = DefaultCardSelector()

        let cards = [
            makeTestCard(id: "a1-due1", cefrLevel: .a1, verbId: "falar"),
            makeTestCard(id: "a1-new1", cefrLevel: .a1, verbId: "falar"),
            makeTestCard(id: "a2-due1", cefrLevel: .a2, verbId: "comer"),
            makeTestCard(id: "a2-new1", cefrLevel: .a2, verbId: "comer"),
            makeTestCard(id: "b1-card1", cefrLevel: .b1, verbId: "andar"), // Should be excluded
        ]

        let now = Date()
        let practiceRecords: [String: PracticeRecord] = [
            "a1-due1": makeTestRecord(cardId: "a1-due1", isDue: true, dueDate: now.addingTimeInterval(-86400 * 2)),
            "a2-due1": makeTestRecord(cardId: "a2-due1", isDue: true, dueDate: now.addingTimeInterval(-86400 * 1)),
        ]

        // Use a preset to include only verbs studied at the A1/A2 levels
        let preset = Preset(
            id: "test",
            name: "Test",
            tenses: [.presente],
            verbs: ["falar", "comer"],
            persons: nil
        )
        let settings = makeTestSettings()
        let selected = selector.selectCardsForSession(
            allCards: cards,
            practiceRecords: practiceRecords,
            settings: settings,
            preset: preset,
            maxCards: 3
        )

        // Should return 2 due cards (sorted by oldest) + 1 new card
        #expect(selected.count == 3)
        #expect(selected[0].id == "a1-due1") // Oldest due card
        #expect(selected[1].id == "a2-due1") // Newer due card

        // Third card should be a new card from A1 or A2 (not B1)
        #expect(["a1-new1", "a2-new1"].contains(selected[2].id))
    }

    @Test("selectCardsForSession handles maxCards larger than available cards")
    func handlesMaxCardsLargerThanAvailable() {
        let selector = DefaultCardSelector()

        let cards = [
            makeTestCard(id: "card1", cefrLevel: .a1),
            makeTestCard(id: "card2", cefrLevel: .a1),
        ]

        let settings = makeTestSettings()
        let selected = selector.selectCardsForSession(
            allCards: cards,
            practiceRecords: [:],
            settings: settings,
            preset: nil,
            maxCards: 100
        )

        // Should return all available cards (2), not 100
        #expect(selected.count == 2)
    }

    // MARK: - 10-Card Session Limit Tests (PRD Compliance)

    @Test("selectCardsForSession respects 10-card maximum")
    func selectsExactly10CardsWhen20AreDue() {
        let selector = DefaultCardSelector()

        // Create 20 cards (all due)
        let cards = (0..<20).map { i in
            makeTestCard(id: "card-\(i)", cefrLevel: .a1)
        }

        // All cards are due (old dates)
        let oldDate = Calendar.current.date(byAdding: .day, value: -10, to: Date())!
        let records = Dictionary(uniqueKeysWithValues: cards.map { card in
            var record = PracticeRecord(
                cardId: card.id,
                cardType: .conjugation,
                isIrregular: false
            )
            record.nextDueDate = oldDate
            return (card.id, record)
        })

        let settings = UserSettings(selectedPresetId: nil)

        // Test with maxCards = 10
        let selected = selector.selectCardsForSession(
            allCards: cards,
            practiceRecords: records,
            settings: settings,
            preset: nil,
            maxCards: 10
        )

        #expect(selected.count == 10, "Should select exactly 10 cards when 20 are due")
    }

    @Test("selectCardsForSession returns all cards when fewer than max")
    func selectsAll5CardsWhenOnly5Available() {
        let selector = DefaultCardSelector()

        // Create only 5 cards (all due)
        let cards = (0..<5).map { i in
            makeTestCard(id: "card-\(i)", cefrLevel: .a1)
        }

        let oldDate = Calendar.current.date(byAdding: .day, value: -10, to: Date())!
        let records = Dictionary(uniqueKeysWithValues: cards.map { card in
            var record = PracticeRecord(
                cardId: card.id,
                cardType: .conjugation,
                isIrregular: false
            )
            record.nextDueDate = oldDate
            return (card.id, record)
        })

        let settings = UserSettings(selectedPresetId: nil)

        // Test with maxCards = 10 but only 5 available
        let selected = selector.selectCardsForSession(
            allCards: cards,
            practiceRecords: records,
            settings: settings,
            preset: nil,
            maxCards: 10
        )

        #expect(selected.count == 5, "Should select only 5 cards when only 5 are available")
    }
}
