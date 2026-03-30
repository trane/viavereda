import Testing
import Foundation
@testable import ViaVeredaCore

@Suite("SessionTypeSelector Tests")
struct SessionTypeSelectorTests {

    // MARK: - Test Helpers

    func makeConjugationCard(
        id: String,
        verbId: String = "falar",
        tense: Tense = .presente,
        level: CEFRLevel = .a1
    ) -> ConjugationCard {
        ConjugationCard(
            id: id,
            verbId: verbId,
            infinitive: "falar",
            tense: tense,
            cefrLevel: level,
            isIrregular: false,
            isReflexive: false,
            sentenceTemplate: "Eu ____ português.",
            conjugations: [.eu: "falo"]
        )
    }

    func makeVocabCard(
        id: String,
        baseWord: String = "casa",
        level: CEFRLevel = .a1
    ) -> VocabCard {
        VocabCard(
            id: id,
            baseWord: baseWord,
            gender: .feminine,
            cefrLevel: level,
            meanings: [VocabMeaning(english: "house", cefrLevel: level)]
        )
    }

    func makeDueRecord(for cardId: String, cardType: CardType, daysOverdue: Int = 1) -> PracticeRecord {
        var record = PracticeRecord(cardId: cardId, cardType: cardType)
        record.nextDueDate = Date().addingTimeInterval(-Double(daysOverdue) * 86400)
        record.interval = 1
        record.repetitions = 1
        return record
    }

    func makeNotDueRecord(for cardId: String, cardType: CardType) -> PracticeRecord {
        var record = PracticeRecord(cardId: cardId, cardType: cardType)
        record.nextDueDate = Date().addingTimeInterval(86400 * 7) // Due in a week
        record.interval = 6
        record.repetitions = 2
        return record
    }

    // MARK: - Basic Recommendation Tests

    @Test("recommend returns conjugation when no due cards exist")
    func recommendDefaultsToConjugationWhenNoDueCards() {
        let conjugationCards = [makeConjugationCard(id: "conj-1")]
        let vocabCards = [makeVocabCard(id: "vocab-1")]
        let selector = SessionTypeSelector(
            conjugationCards: conjugationCards,
            vocabCards: vocabCards,
            records: [:],
            settings: UserSettings()
        )

        let recommendation = selector.recommend()

        #expect(recommendation.recommendedType == .conjugation)
        #expect(recommendation.conjugationDueCount == 0)
        #expect(recommendation.vocabularyDueCount == 0)
    }

    @Test("recommend returns conjugation when only conjugation cards are due")
    func recommendConjugationWhenOnlyConjugationDue() {
        let conjugationCards = [makeConjugationCard(id: "conj-1")]
        let vocabCards = [makeVocabCard(id: "vocab-1")]
        let records: [String: PracticeRecord] = [
            "conj-1": makeDueRecord(for: "conj-1", cardType: .conjugation)
        ]
        let selector = SessionTypeSelector(
            conjugationCards: conjugationCards,
            vocabCards: vocabCards,
            records: records,
            settings: UserSettings()
        )

        let recommendation = selector.recommend()

        #expect(recommendation.recommendedType == .conjugation)
        #expect(recommendation.conjugationDueCount == 1)
        #expect(recommendation.vocabularyDueCount == 0)
    }

    @Test("recommend returns vocabulary when only vocabulary cards are due")
    func recommendVocabularyWhenOnlyVocabularyDue() {
        let conjugationCards = [makeConjugationCard(id: "conj-1")]
        let vocabCards = [makeVocabCard(id: "vocab-1")]
        let records: [String: PracticeRecord] = [
            "vocab-1": makeDueRecord(for: "vocab-1", cardType: .vocabulary)
        ]
        let selector = SessionTypeSelector(
            conjugationCards: conjugationCards,
            vocabCards: vocabCards,
            records: records,
            settings: UserSettings()
        )

        let recommendation = selector.recommend()

        #expect(recommendation.recommendedType == .vocabulary)
        #expect(recommendation.conjugationDueCount == 0)
        #expect(recommendation.vocabularyDueCount == 1)
    }

    // MARK: - Oldest Due Date Comparison Tests

    @Test("recommend returns type with oldest due date when both have due cards")
    func recommendTypeWithOldestDueDate() {
        let conjugationCards = [makeConjugationCard(id: "conj-1")]
        let vocabCards = [makeVocabCard(id: "vocab-1")]
        let records: [String: PracticeRecord] = [
            // Conjugation due 3 days ago (older)
            "conj-1": makeDueRecord(for: "conj-1", cardType: .conjugation, daysOverdue: 3),
            // Vocab due 1 day ago (newer)
            "vocab-1": makeDueRecord(for: "vocab-1", cardType: .vocabulary, daysOverdue: 1)
        ]
        let selector = SessionTypeSelector(
            conjugationCards: conjugationCards,
            vocabCards: vocabCards,
            records: records,
            settings: UserSettings()
        )

        let recommendation = selector.recommend()

        #expect(recommendation.recommendedType == .conjugation)
    }

    @Test("recommend returns vocabulary when vocab has older due date")
    func recommendVocabularyWhenOlderDueDate() {
        let conjugationCards = [makeConjugationCard(id: "conj-1")]
        let vocabCards = [makeVocabCard(id: "vocab-1")]
        let records: [String: PracticeRecord] = [
            // Conjugation due 1 day ago
            "conj-1": makeDueRecord(for: "conj-1", cardType: .conjugation, daysOverdue: 1),
            // Vocab due 5 days ago (older)
            "vocab-1": makeDueRecord(for: "vocab-1", cardType: .vocabulary, daysOverdue: 5)
        ]
        let selector = SessionTypeSelector(
            conjugationCards: conjugationCards,
            vocabCards: vocabCards,
            records: records,
            settings: UserSettings()
        )

        let recommendation = selector.recommend()

        #expect(recommendation.recommendedType == .vocabulary)
    }

    @Test("recommend finds oldest among multiple due cards")
    func recommendFindsOldestAmongMultipleDueCards() {
        let conjugationCards = [
            makeConjugationCard(id: "conj-1"),
            makeConjugationCard(id: "conj-2"),
            makeConjugationCard(id: "conj-3")
        ]
        let vocabCards = [
            makeVocabCard(id: "vocab-1"),
            makeVocabCard(id: "vocab-2")
        ]
        let records: [String: PracticeRecord] = [
            "conj-1": makeDueRecord(for: "conj-1", cardType: .conjugation, daysOverdue: 2),
            "conj-2": makeDueRecord(for: "conj-2", cardType: .conjugation, daysOverdue: 4),
            "conj-3": makeDueRecord(for: "conj-3", cardType: .conjugation, daysOverdue: 1),
            "vocab-1": makeDueRecord(for: "vocab-1", cardType: .vocabulary, daysOverdue: 3),
            "vocab-2": makeDueRecord(for: "vocab-2", cardType: .vocabulary, daysOverdue: 10) // Oldest overall
        ]
        let selector = SessionTypeSelector(
            conjugationCards: conjugationCards,
            vocabCards: vocabCards,
            records: records,
            settings: UserSettings()
        )

        let recommendation = selector.recommend()

        // vocab-2 is 10 days overdue, oldest of all
        #expect(recommendation.recommendedType == .vocabulary)
        #expect(recommendation.conjugationDueCount == 3)
        #expect(recommendation.vocabularyDueCount == 2)
    }

    @Test("recommend returns conjugation when due dates are equal")
    func recommendConjugationWhenDueDatesEqual() {
        let conjugationCards = [makeConjugationCard(id: "conj-1")]
        let vocabCards = [makeVocabCard(id: "vocab-1")]
        // Same overdue duration
        let records: [String: PracticeRecord] = [
            "conj-1": makeDueRecord(for: "conj-1", cardType: .conjugation, daysOverdue: 2),
            "vocab-1": makeDueRecord(for: "vocab-1", cardType: .vocabulary, daysOverdue: 2)
        ]
        let selector = SessionTypeSelector(
            conjugationCards: conjugationCards,
            vocabCards: vocabCards,
            records: records,
            settings: UserSettings()
        )

        let recommendation = selector.recommend()

        // When equal, prefer conjugation (alphabetically first, or by convention)
        #expect(recommendation.recommendedType == .conjugation)
    }

    // MARK: - Due Count Tests

    @Test("dueCount returns correct count for conjugation")
    func dueCountForConjugation() {
        let conjugationCards = [
            makeConjugationCard(id: "conj-1"),
            makeConjugationCard(id: "conj-2"),
            makeConjugationCard(id: "conj-3")
        ]
        let vocabCards = [makeVocabCard(id: "vocab-1")]
        let records: [String: PracticeRecord] = [
            "conj-1": makeDueRecord(for: "conj-1", cardType: .conjugation),
            "conj-2": makeDueRecord(for: "conj-2", cardType: .conjugation),
            "conj-3": makeNotDueRecord(for: "conj-3", cardType: .conjugation)
        ]
        let selector = SessionTypeSelector(
            conjugationCards: conjugationCards,
            vocabCards: vocabCards,
            records: records,
            settings: UserSettings()
        )

        let count = selector.dueCount(for: .conjugation)

        #expect(count == 2)
    }

    @Test("dueCount returns correct count for vocabulary")
    func dueCountForVocabulary() {
        let conjugationCards = [makeConjugationCard(id: "conj-1")]
        let vocabCards = [
            makeVocabCard(id: "vocab-1"),
            makeVocabCard(id: "vocab-2"),
            makeVocabCard(id: "vocab-3"),
            makeVocabCard(id: "vocab-4")
        ]
        let records: [String: PracticeRecord] = [
            "vocab-1": makeDueRecord(for: "vocab-1", cardType: .vocabulary),
            "vocab-2": makeDueRecord(for: "vocab-2", cardType: .vocabulary),
            "vocab-3": makeDueRecord(for: "vocab-3", cardType: .vocabulary),
            "vocab-4": makeNotDueRecord(for: "vocab-4", cardType: .vocabulary)
        ]
        let selector = SessionTypeSelector(
            conjugationCards: conjugationCards,
            vocabCards: vocabCards,
            records: records,
            settings: UserSettings()
        )

        let count = selector.dueCount(for: .vocabulary)

        #expect(count == 3)
    }

    @Test("dueCount returns zero when no records exist")
    func dueCountZeroWhenNoRecords() {
        let conjugationCards = [makeConjugationCard(id: "conj-1")]
        let vocabCards = [makeVocabCard(id: "vocab-1")]
        let selector = SessionTypeSelector(
            conjugationCards: conjugationCards,
            vocabCards: vocabCards,
            records: [:],
            settings: UserSettings()
        )

        #expect(selector.dueCount(for: .conjugation) == 0)
        #expect(selector.dueCount(for: .vocabulary) == 0)
    }

    // MARK: - Edge Cases

    @Test("recommend handles empty card arrays")
    func recommendHandlesEmptyCards() {
        let selector = SessionTypeSelector(
            conjugationCards: [],
            vocabCards: [],
            records: [:],
            settings: UserSettings()
        )

        let recommendation = selector.recommend()

        #expect(recommendation.recommendedType == .conjugation)
        #expect(recommendation.conjugationDueCount == 0)
        #expect(recommendation.vocabularyDueCount == 0)
    }

    @Test("recommend ignores cards without matching records")
    func recommendIgnoresCardsWithoutRecords() {
        let conjugationCards = [
            makeConjugationCard(id: "conj-1"),
            makeConjugationCard(id: "conj-2")
        ]
        let vocabCards = [
            makeVocabCard(id: "vocab-1"),
            makeVocabCard(id: "vocab-2")
        ]
        // Only one card of each type has a record
        let records: [String: PracticeRecord] = [
            "conj-1": makeDueRecord(for: "conj-1", cardType: .conjugation, daysOverdue: 1),
            "vocab-1": makeDueRecord(for: "vocab-1", cardType: .vocabulary, daysOverdue: 5)
        ]
        let selector = SessionTypeSelector(
            conjugationCards: conjugationCards,
            vocabCards: vocabCards,
            records: records,
            settings: UserSettings()
        )

        let recommendation = selector.recommend()

        // vocab-1 is more overdue
        #expect(recommendation.recommendedType == .vocabulary)
        #expect(recommendation.conjugationDueCount == 1)
        #expect(recommendation.vocabularyDueCount == 1)
    }

    @Test("recommend excludes not-due cards from count")
    func recommendExcludesNotDueCards() {
        let conjugationCards = [
            makeConjugationCard(id: "conj-1"),
            makeConjugationCard(id: "conj-2")
        ]
        let vocabCards = [makeVocabCard(id: "vocab-1")]
        let records: [String: PracticeRecord] = [
            "conj-1": makeDueRecord(for: "conj-1", cardType: .conjugation),
            "conj-2": makeNotDueRecord(for: "conj-2", cardType: .conjugation),
            "vocab-1": makeNotDueRecord(for: "vocab-1", cardType: .vocabulary)
        ]
        let selector = SessionTypeSelector(
            conjugationCards: conjugationCards,
            vocabCards: vocabCards,
            records: records,
            settings: UserSettings()
        )

        let recommendation = selector.recommend()

        #expect(recommendation.recommendedType == .conjugation)
        #expect(recommendation.conjugationDueCount == 1)
        #expect(recommendation.vocabularyDueCount == 0)
    }

    // MARK: - Recommendation Struct Tests

    @Test("recommendation includes oldest due dates")
    func recommendationIncludesOldestDueDates() {
        let now = Date()
        let conjugationCards = [
            makeConjugationCard(id: "conj-1"),
            makeConjugationCard(id: "conj-2")
        ]
        let vocabCards = [
            makeVocabCard(id: "vocab-1"),
            makeVocabCard(id: "vocab-2")
        ]
        // Set specific due dates
        var conjRecord1 = PracticeRecord(cardId: "conj-1", cardType: .conjugation)
        conjRecord1.nextDueDate = now.addingTimeInterval(-86400 * 5) // 5 days ago
        conjRecord1.interval = 1
        conjRecord1.repetitions = 1

        var conjRecord2 = PracticeRecord(cardId: "conj-2", cardType: .conjugation)
        conjRecord2.nextDueDate = now.addingTimeInterval(-86400 * 2) // 2 days ago
        conjRecord2.interval = 1
        conjRecord2.repetitions = 1

        var vocabRecord1 = PracticeRecord(cardId: "vocab-1", cardType: .vocabulary)
        vocabRecord1.nextDueDate = now.addingTimeInterval(-86400 * 3) // 3 days ago
        vocabRecord1.interval = 1
        vocabRecord1.repetitions = 1

        var vocabRecord2 = PracticeRecord(cardId: "vocab-2", cardType: .vocabulary)
        vocabRecord2.nextDueDate = now.addingTimeInterval(-86400 * 1) // 1 day ago
        vocabRecord2.interval = 1
        vocabRecord2.repetitions = 1

        let records: [String: PracticeRecord] = [
            "conj-1": conjRecord1,
            "conj-2": conjRecord2,
            "vocab-1": vocabRecord1,
            "vocab-2": vocabRecord2
        ]
        let selector = SessionTypeSelector(
            conjugationCards: conjugationCards,
            vocabCards: vocabCards,
            records: records,
            settings: UserSettings()
        )

        let recommendation = selector.recommend()

        // Oldest conjugation is 5 days ago
        #expect(recommendation.oldestConjugationDueDate != nil)
        // Oldest vocabulary is 3 days ago
        #expect(recommendation.oldestVocabularyDueDate != nil)
        // Conjugation should be recommended (5 days > 3 days overdue)
        #expect(recommendation.recommendedType == .conjugation)
    }

    @Test("recommendation has nil dates when no due cards")
    func recommendationNilDatesWhenNoDueCards() {
        let conjugationCards = [makeConjugationCard(id: "conj-1")]
        let vocabCards = [makeVocabCard(id: "vocab-1")]
        let selector = SessionTypeSelector(
            conjugationCards: conjugationCards,
            vocabCards: vocabCards,
            records: [:],
            settings: UserSettings()
        )

        let recommendation = selector.recommend()

        #expect(recommendation.oldestConjugationDueDate == nil)
        #expect(recommendation.oldestVocabularyDueDate == nil)
    }

    // MARK: - SessionType Enum Tests

    @Test("SessionType has correct raw values")
    func sessionTypeRawValues() {
        #expect(SessionType.conjugation.rawValue == "conjugation")
        #expect(SessionType.vocabulary.rawValue == "vocabulary")
    }

    @Test("SessionTypeRecommendation is Equatable")
    func sessionTypeRecommendationEquatable() {
        let rec1 = SessionTypeRecommendation(
            recommendedType: .conjugation,
            conjugationDueCount: 5,
            vocabularyDueCount: 3
        )
        let rec2 = SessionTypeRecommendation(
            recommendedType: .conjugation,
            conjugationDueCount: 5,
            vocabularyDueCount: 3
        )
        let rec3 = SessionTypeRecommendation(
            recommendedType: .vocabulary,
            conjugationDueCount: 5,
            vocabularyDueCount: 3
        )

        #expect(rec1 == rec2)
        #expect(rec1 != rec3)
    }

    // MARK: - Settings-Based Defaulting Tests

    @Test("recommend returns vocabulary when only vocab enabled and no due cards")
    func recommendVocabularyWhenOnlyVocabEnabledNoDueCards() {
        let conjugationCards = [makeConjugationCard(id: "conj-1")]
        let vocabCards = [makeVocabCard(id: "vocab-1")]
        var settings = UserSettings()
        settings.conjugationPracticeEnabled = false
        settings.vocabularyPracticeEnabled = true

        let selector = SessionTypeSelector(
            conjugationCards: conjugationCards,
            vocabCards: vocabCards,
            records: [:],
            settings: settings
        )

        let recommendation = selector.recommend()

        #expect(recommendation.recommendedType == .vocabulary)
        #expect(recommendation.conjugationDueCount == 0)
        #expect(recommendation.vocabularyDueCount == 0)
    }

    @Test("recommend returns conjugation when only conjugation enabled and no due cards")
    func recommendConjugationWhenOnlyConjugationEnabledNoDueCards() {
        let conjugationCards = [makeConjugationCard(id: "conj-1")]
        let vocabCards = [makeVocabCard(id: "vocab-1")]
        var settings = UserSettings()
        settings.conjugationPracticeEnabled = true
        settings.vocabularyPracticeEnabled = false

        let selector = SessionTypeSelector(
            conjugationCards: conjugationCards,
            vocabCards: vocabCards,
            records: [:],
            settings: settings
        )

        let recommendation = selector.recommend()

        #expect(recommendation.recommendedType == .conjugation)
        #expect(recommendation.conjugationDueCount == 0)
        #expect(recommendation.vocabularyDueCount == 0)
    }

    @Test("recommend returns conjugation when both enabled and no due cards")
    func recommendConjugationWhenBothEnabledNoDueCards() {
        let conjugationCards = [makeConjugationCard(id: "conj-1")]
        let vocabCards = [makeVocabCard(id: "vocab-1")]
        var settings = UserSettings()
        settings.conjugationPracticeEnabled = true
        settings.vocabularyPracticeEnabled = true

        let selector = SessionTypeSelector(
            conjugationCards: conjugationCards,
            vocabCards: vocabCards,
            records: [:],
            settings: settings
        )

        let recommendation = selector.recommend()

        #expect(recommendation.recommendedType == .conjugation)
    }

    @Test("recommend returns conjugation when neither enabled and no due cards")
    func recommendConjugationWhenNeitherEnabledNoDueCards() {
        let conjugationCards = [makeConjugationCard(id: "conj-1")]
        let vocabCards = [makeVocabCard(id: "vocab-1")]
        var settings = UserSettings()
        settings.conjugationPracticeEnabled = false
        settings.vocabularyPracticeEnabled = false

        let selector = SessionTypeSelector(
            conjugationCards: conjugationCards,
            vocabCards: vocabCards,
            records: [:],
            settings: settings
        )

        let recommendation = selector.recommend()

        // Edge case: neither enabled, defaults to conjugation
        #expect(recommendation.recommendedType == .conjugation)
    }

    @Test("recommend ignores disabled conjugation due cards")
    func recommendIgnoresDisabledConjugationDueCards() {
        let conjugationCards = [makeConjugationCard(id: "conj-1")]
        let vocabCards = [makeVocabCard(id: "vocab-1")]
        let records: [String: PracticeRecord] = [
            "conj-1": makeDueRecord(for: "conj-1", cardType: .conjugation)
        ]
        var settings = UserSettings()
        settings.conjugationPracticeEnabled = false
        settings.vocabularyPracticeEnabled = true

        let selector = SessionTypeSelector(
            conjugationCards: conjugationCards,
            vocabCards: vocabCards,
            records: records,
            settings: settings
        )

        let recommendation = selector.recommend()

        // Despite conjugation being due, it's disabled - recommend vocab
        #expect(recommendation.recommendedType == .vocabulary)
        #expect(recommendation.conjugationDueCount == 0)
        #expect(recommendation.vocabularyDueCount == 0)
    }

    @Test("recommend ignores disabled vocabulary due cards")
    func recommendIgnoresDisabledVocabularyDueCards() {
        let conjugationCards = [makeConjugationCard(id: "conj-1")]
        let vocabCards = [makeVocabCard(id: "vocab-1")]
        let records: [String: PracticeRecord] = [
            "vocab-1": makeDueRecord(for: "vocab-1", cardType: .vocabulary)
        ]
        var settings = UserSettings()
        settings.conjugationPracticeEnabled = true
        settings.vocabularyPracticeEnabled = false

        let selector = SessionTypeSelector(
            conjugationCards: conjugationCards,
            vocabCards: vocabCards,
            records: records,
            settings: settings
        )

        let recommendation = selector.recommend()

        // Despite vocab being due, it's disabled - recommend conjugation
        #expect(recommendation.recommendedType == .conjugation)
        #expect(recommendation.conjugationDueCount == 0)
        #expect(recommendation.vocabularyDueCount == 0)
    }

    @Test("dueCount returns zero for disabled practice type")
    func dueCountZeroForDisabledType() {
        let conjugationCards = [makeConjugationCard(id: "conj-1")]
        let vocabCards = [makeVocabCard(id: "vocab-1")]
        let records: [String: PracticeRecord] = [
            "conj-1": makeDueRecord(for: "conj-1", cardType: .conjugation),
            "vocab-1": makeDueRecord(for: "vocab-1", cardType: .vocabulary)
        ]
        var settings = UserSettings()
        settings.conjugationPracticeEnabled = false
        settings.vocabularyPracticeEnabled = true

        let selector = SessionTypeSelector(
            conjugationCards: conjugationCards,
            vocabCards: vocabCards,
            records: records,
            settings: settings
        )

        #expect(selector.dueCount(for: .conjugation) == 0)
        #expect(selector.dueCount(for: .vocabulary) == 1)
    }
}
