import Testing
import Foundation
@testable import ViaVeredaCore

@Suite("KnowledgeScoreCalculator Tests")
struct KnowledgeScoreCalculatorTests {

    // MARK: - Helpers

    func makeCard(
        id: String,
        tense: Tense,
        verbId: String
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

    func makeRecord(cardId: String, interval: Int) -> PracticeRecord {
        var record = PracticeRecord(cardId: cardId, cardType: .conjugation)
        record.interval = interval
        return record
    }

    // MARK: - Tests

    @Test("score returns 0 for presets with no matching cards")
    func scoreNoMatchingCards() {
        let calculator = KnowledgeScoreCalculator()
        let cards = [
            makeCard(id: "card1", tense: .presente, verbId: "falar")
        ]

        let preset = Preset(
            id: "preset",
            name: "Preset",
            tenses: [.preteritoPerfeito],
            verbs: nil,
            persons: nil
        )

        let score = calculator.score(
            for: preset,
            cards: cards,
            practiceRecords: [:]
        )

        #expect(score == 0.0)
    }

    @Test("score returns 0 when no cards reach mastery threshold")
    func scoreNoMasteredCards() {
        let calculator = KnowledgeScoreCalculator()
        let cards = [
            makeCard(id: "card1", tense: .presente, verbId: "falar"),
            makeCard(id: "card2", tense: .presente, verbId: "trabalhar")
        ]

        let preset = Preset(
            id: "preset",
            name: "Preset",
            tenses: [.presente],
            verbs: nil,
            persons: nil
        )

        let practiceRecords: [String: PracticeRecord] = [
            "card1": makeRecord(cardId: "card1", interval: 5),
            "card2": makeRecord(cardId: "card2", interval: 13)
        ]

        let score = calculator.score(
            for: preset,
            cards: cards,
            practiceRecords: practiceRecords
        )

        #expect(score == 0.0)
    }

    @Test("score returns 1 when all matching cards are mastered")
    func scoreAllMasteredCards() {
        let calculator = KnowledgeScoreCalculator()
        let cards = [
            makeCard(id: "card1", tense: .presente, verbId: "falar"),
            makeCard(id: "card2", tense: .presente, verbId: "trabalhar"),
            makeCard(id: "card3", tense: .presente, verbId: "estudar")
        ]

        let preset = Preset(
            id: "preset",
            name: "Preset",
            tenses: [.presente],
            verbs: nil,
            persons: nil
        )

        let practiceRecords: [String: PracticeRecord] = [
            "card1": makeRecord(cardId: "card1", interval: 14),
            "card2": makeRecord(cardId: "card2", interval: 21),
            "card3": makeRecord(cardId: "card3", interval: 30)
        ]

        let score = calculator.score(
            for: preset,
            cards: cards,
            practiceRecords: practiceRecords
        )

        #expect(score == 1.0)
    }

    @Test("score filters by preset verbs and counts mastered ratio")
    func scorePartialMastery() {
        let calculator = KnowledgeScoreCalculator()
        let cards = [
            makeCard(id: "card1", tense: .presente, verbId: "ser"),
            makeCard(id: "card2", tense: .presente, verbId: "estar"),
            makeCard(id: "card3", tense: .presente, verbId: "falar")
        ]

        let preset = Preset(
            id: "preset",
            name: "Preset",
            tenses: [.presente],
            verbs: ["ser", "estar"],
            persons: nil
        )

        let practiceRecords: [String: PracticeRecord] = [
            "card1": makeRecord(cardId: "card1", interval: 20)
        ]

        let score = calculator.score(
            for: preset,
            cards: cards,
            practiceRecords: practiceRecords
        )

        #expect(score == 0.5)
    }
}
