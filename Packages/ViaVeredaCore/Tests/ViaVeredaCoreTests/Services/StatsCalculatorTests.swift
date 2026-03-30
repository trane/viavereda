import Testing
import Foundation
@testable import ViaVeredaCore

@Suite("StatsCalculator Tests")
struct StatsCalculatorTests {

    // MARK: - Test Data Helpers

    func makeTestCard(
        id: String = "falar-presente",
        verbId: String = "falar",
        tense: Tense = .presente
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
            sentenceTemplate: "____ português todos os dias.",
            conjugations: conjugations
        )
    }

    func makeTestRecord(
        cardId: String = "falar-presente",
        easeFactor: Double = 2.5,
        interval: Int = 0,
        lastPracticedDate: Date? = nil
    ) -> PracticeRecord {
        var record = PracticeRecord(
            cardId: cardId,
            cardType: .conjugation,
            isIrregular: false
        )
        record.easeFactor = easeFactor
        record.interval = interval
        record.lastPracticedDate = lastPracticedDate
        return record
    }

    // MARK: - Streak Calculation Tests

    @Test("calculateStreak returns 1 for first practice ever")
    func streakFirstPractice() {
        let calculator = DefaultStatsCalculator()
        let sessionDate = Date()

        let streak = calculator.calculateStreak(
            currentStreak: 0,
            lastPracticeDate: nil,
            sessionCompletedDate: sessionDate
        )

        #expect(streak == 1)
    }

    @Test("calculateStreak maintains streak on same day practice")
    func streakSameDay() {
        let calculator = DefaultStatsCalculator()
        let calendar = Calendar.current

        // Create two times on the same day
        let morning = calendar.date(from: DateComponents(
            year: 2025, month: 1, day: 15, hour: 9, minute: 0
        ))!
        let evening = calendar.date(from: DateComponents(
            year: 2025, month: 1, day: 15, hour: 20, minute: 0
        ))!

        let streak = calculator.calculateStreak(
            currentStreak: 5,
            lastPracticeDate: morning,
            sessionCompletedDate: evening
        )

        #expect(streak == 5)
    }

    @Test("calculateStreak increments on next day practice")
    func streakNextDay() {
        let calculator = DefaultStatsCalculator()
        let calendar = Calendar.current
        let yesterday = Date()
        let today = calendar.date(byAdding: .day, value: 1, to: yesterday)!

        let streak = calculator.calculateStreak(
            currentStreak: 7,
            lastPracticeDate: yesterday,
            sessionCompletedDate: today
        )

        #expect(streak == 8)
    }

    @Test("calculateStreak resets to 1 on missed day")
    func streakMissedDay() {
        let calculator = DefaultStatsCalculator()
        let calendar = Calendar.current
        let twoDaysAgo = Date()
        let today = calendar.date(byAdding: .day, value: 2, to: twoDaysAgo)!

        let streak = calculator.calculateStreak(
            currentStreak: 10,
            lastPracticeDate: twoDaysAgo,
            sessionCompletedDate: today
        )

        #expect(streak == 1)
    }

    @Test("calculateStreak handles multiple consecutive days correctly")
    func streakMultipleConsecutiveDays() {
        let calculator = DefaultStatsCalculator()
        let calendar = Calendar.current

        var currentStreak = 0
        var lastDate: Date? = nil

        // Simulate 10 consecutive days of practice
        for day in 0..<10 {
            let sessionDate = calendar.date(byAdding: .day, value: day, to: Date())!
            currentStreak = calculator.calculateStreak(
                currentStreak: currentStreak,
                lastPracticeDate: lastDate,
                sessionCompletedDate: sessionDate
            )
            lastDate = sessionDate
        }

        #expect(currentStreak == 10)
    }

    @Test("calculateStreak handles different time zones correctly")
    func streakDifferentTimeZones() {
        let calculator = DefaultStatsCalculator()

        // The implementation uses Calendar.current which uses the system timezone
        // This test verifies that dates created in any timezone are correctly
        // interpreted by the current system calendar
        let calendar = Calendar.current

        // Create two times on the same calendar day in the current timezone
        let date1 = calendar.date(from: DateComponents(year: 2025, month: 1, day: 15, hour: 1))!
        let date2 = calendar.date(from: DateComponents(year: 2025, month: 1, day: 15, hour: 23))!

        let streak = calculator.calculateStreak(
            currentStreak: 5,
            lastPracticeDate: date1,
            sessionCompletedDate: date2
        )

        // Same calendar day, streak should be maintained
        #expect(streak == 5)
    }

    @Test("calculateStreak handles crossing midnight correctly")
    func streakCrossingMidnight() {
        let calculator = DefaultStatsCalculator()
        var calendar = Calendar.current
        calendar.timeZone = TimeZone.current

        // 11:59 PM on day 1
        let beforeMidnight = calendar.date(from: DateComponents(
            year: 2025, month: 1, day: 15, hour: 23, minute: 59
        ))!

        // 12:01 AM on day 2
        let afterMidnight = calendar.date(from: DateComponents(
            year: 2025, month: 1, day: 16, hour: 0, minute: 1
        ))!

        let streak = calculator.calculateStreak(
            currentStreak: 3,
            lastPracticeDate: beforeMidnight,
            sessionCompletedDate: afterMidnight
        )

        // Should increment to next day
        #expect(streak == 4)
    }

    // MARK: - Tense Mastery Calculation Tests

    @Test("calculateTenseMastery returns 0% for cards with no practice")
    func tenseMasteryNoPractice() {
        let calculator = DefaultStatsCalculator()
        let cards = [
            makeTestCard(id: "falar-presente", verbId: "falar", tense: .presente)
        ]
        let records: [PracticeRecord] = []

        let mastery = calculator.calculateTenseMastery(
            practiceRecords: records,
            cards: cards
        )

        #expect(mastery[.presente] == 0.0)
    }

    @Test("calculateTenseMastery returns 0% for cards with interval < 21 days")
    func tenseMasteryLowInterval() {
        let calculator = DefaultStatsCalculator()
        let cards = [
            makeTestCard(id: "falar-presente", verbId: "falar", tense: .presente)
        ]
        let records = [
            makeTestRecord(cardId: "falar-presente", interval: 20)
        ]

        let mastery = calculator.calculateTenseMastery(
            practiceRecords: records,
            cards: cards
        )

        #expect(mastery[.presente] == 0.0)
    }

    @Test("calculateTenseMastery returns 100% when all cards have interval >= 21 days")
    func tenseMasteryFullMastery() {
        let calculator = DefaultStatsCalculator()
        let cards = [
            makeTestCard(id: "falar-presente", verbId: "falar", tense: .presente),
            makeTestCard(id: "estar-presente", verbId: "estar", tense: .presente)
        ]
        let records = [
            makeTestRecord(cardId: "falar-presente", interval: 21),
            makeTestRecord(cardId: "estar-presente", interval: 30)
        ]

        let mastery = calculator.calculateTenseMastery(
            practiceRecords: records,
            cards: cards
        )

        #expect(mastery[.presente] == 100.0)
    }

    @Test("calculateTenseMastery returns correct percentage for partial mastery")
    func tenseMasteryPartialMastery() {
        let calculator = DefaultStatsCalculator()
        let cards = [
            makeTestCard(id: "falar-presente", verbId: "falar", tense: .presente),
            makeTestCard(id: "estar-presente", verbId: "estar", tense: .presente),
            makeTestCard(id: "ter-presente", verbId: "ter", tense: .presente),
            makeTestCard(id: "ir-presente", verbId: "ir", tense: .presente)
        ]
        let records = [
            makeTestRecord(cardId: "falar-presente", interval: 21),  // mastered
            makeTestRecord(cardId: "estar-presente", interval: 10),  // not mastered
            makeTestRecord(cardId: "ter-presente", interval: 25),    // mastered
            makeTestRecord(cardId: "ir-presente", interval: 5)       // not mastered
        ]

        let mastery = calculator.calculateTenseMastery(
            practiceRecords: records,
            cards: cards
        )

        // 2 out of 4 cards mastered = 50%
        #expect(mastery[.presente] == 50.0)
    }

    @Test("calculateTenseMastery handles empty card list")
    func tenseMasteryEmptyCards() {
        let calculator = DefaultStatsCalculator()
        let cards: [ConjugationCard] = []
        let records: [PracticeRecord] = []

        let mastery = calculator.calculateTenseMastery(
            practiceRecords: records,
            cards: cards
        )

        #expect(mastery.isEmpty)
    }

    @Test("calculateTenseMastery handles multiple tenses correctly")
    func tenseMasteryMultipleTenses() {
        let calculator = DefaultStatsCalculator()
        let cards = [
            // Presente: 2/3 mastered (66.67%)
            makeTestCard(id: "falar-presente", verbId: "falar", tense: .presente),
            makeTestCard(id: "estar-presente", verbId: "estar", tense: .presente),
            makeTestCard(id: "ter-presente", verbId: "ter", tense: .presente),
            // Preterito Perfeito: 1/2 mastered (50%)
            makeTestCard(id: "falar-pp", verbId: "falar", tense: .preteritoPerfeito),
            makeTestCard(id: "estar-pp", verbId: "estar", tense: .preteritoPerfeito)
        ]
        let records = [
            makeTestRecord(cardId: "falar-presente", interval: 21),
            makeTestRecord(cardId: "estar-presente", interval: 25),
            makeTestRecord(cardId: "ter-presente", interval: 10),
            makeTestRecord(cardId: "falar-pp", interval: 30),
            makeTestRecord(cardId: "estar-pp", interval: 5)
        ]

        let mastery = calculator.calculateTenseMastery(
            practiceRecords: records,
            cards: cards
        )

        // Use approximate comparison due to floating point arithmetic
        #expect(abs(mastery[.presente]! - 66.67) < 0.01)
        #expect(mastery[.preteritoPerfeito] == 50.0)
    }

    @Test("calculateTenseMastery tests all 10 tenses")
    func tenseMasteryAllTenses() {
        let calculator = DefaultStatsCalculator()

        // Create one card for each tense
        var cards: [ConjugationCard] = []
        var records: [PracticeRecord] = []

        for (index, tense) in Tense.allCases.enumerated() {
            let cardId = "verb-\(tense.rawValue)"
            cards.append(makeTestCard(id: cardId, verbId: "verb", tense: tense))

            // Alternate between mastered and not mastered
            let interval = index % 2 == 0 ? 21 : 10
            records.append(makeTestRecord(cardId: cardId, interval: interval))
        }

        let mastery = calculator.calculateTenseMastery(
            practiceRecords: records,
            cards: cards
        )

        // Verify we have mastery data for all tenses
        #expect(mastery.count == Tense.allCases.count)

        // Verify each tense has correct mastery
        for (index, tense) in Tense.allCases.enumerated() {
            let expectedMastery = index % 2 == 0 ? 100.0 : 0.0
            #expect(mastery[tense] == expectedMastery)
        }
    }

    // MARK: - Weak Verbs Tests

    @Test("findWeakVerbs returns empty array when no records")
    func weakVerbsNoRecords() {
        let calculator = DefaultStatsCalculator()
        let cards = [
            makeTestCard(id: "falar-presente", verbId: "falar", tense: .presente)
        ]
        let records: [PracticeRecord] = []

        let weakVerbs = calculator.findWeakVerbs(
            practiceRecords: records,
            cards: cards,
            limit: 5
        )

        #expect(weakVerbs.isEmpty)
    }

    @Test("findWeakVerbs returns verbs sorted by lowest ease factor")
    func weakVerbsSortedByEaseFactor() {
        let calculator = DefaultStatsCalculator()
        let cards = [
            makeTestCard(id: "falar-presente", verbId: "falar", tense: .presente),
            makeTestCard(id: "estar-presente", verbId: "estar", tense: .presente),
            makeTestCard(id: "ter-presente", verbId: "ter", tense: .presente)
        ]
        let records = [
            makeTestRecord(cardId: "falar-presente", easeFactor: 2.5),
            makeTestRecord(cardId: "estar-presente", easeFactor: 1.8),
            makeTestRecord(cardId: "ter-presente", easeFactor: 2.2)
        ]

        let weakVerbs = calculator.findWeakVerbs(
            practiceRecords: records,
            cards: cards,
            limit: 3
        )

        // Should be sorted: estar (1.8), ter (2.2), falar (2.5)
        #expect(weakVerbs.count == 3)
        #expect(weakVerbs[0].verbId == "estar")
        #expect(weakVerbs[1].verbId == "ter")
        #expect(weakVerbs[2].verbId == "falar")
    }

    @Test("findWeakVerbs aggregates ease factors across multiple cards per verb")
    func weakVerbsAggregatesEaseFactors() {
        let calculator = DefaultStatsCalculator()
        let cards = [
            // falar has 2 cards: average = (2.0 + 2.4) / 2 = 2.2
            makeTestCard(id: "falar-presente", verbId: "falar", tense: .presente),
            makeTestCard(id: "falar-pp", verbId: "falar", tense: .preteritoPerfeito),
            // estar has 1 card: average = 1.8
            makeTestCard(id: "estar-presente", verbId: "estar", tense: .presente)
        ]
        let records = [
            makeTestRecord(cardId: "falar-presente", easeFactor: 2.0),
            makeTestRecord(cardId: "falar-pp", easeFactor: 2.4),
            makeTestRecord(cardId: "estar-presente", easeFactor: 1.8)
        ]

        let weakVerbs = calculator.findWeakVerbs(
            practiceRecords: records,
            cards: cards,
            limit: 2
        )

        // estar (1.8) should come before falar (2.2)
        #expect(weakVerbs.count == 2)
        #expect(weakVerbs[0].verbId == "estar")
        #expect(weakVerbs[1].verbId == "falar")
    }

    @Test("findWeakVerbs respects limit parameter")
    func weakVerbsRespectsLimit() {
        let calculator = DefaultStatsCalculator()
        let cards = [
            makeTestCard(id: "falar-presente", verbId: "falar", tense: .presente),
            makeTestCard(id: "estar-presente", verbId: "estar", tense: .presente),
            makeTestCard(id: "ter-presente", verbId: "ter", tense: .presente),
            makeTestCard(id: "ir-presente", verbId: "ir", tense: .presente),
            makeTestCard(id: "ser-presente", verbId: "ser", tense: .presente)
        ]
        let records = [
            makeTestRecord(cardId: "falar-presente", easeFactor: 2.5),
            makeTestRecord(cardId: "estar-presente", easeFactor: 1.8),
            makeTestRecord(cardId: "ter-presente", easeFactor: 2.2),
            makeTestRecord(cardId: "ir-presente", easeFactor: 1.5),
            makeTestRecord(cardId: "ser-presente", easeFactor: 2.8)
        ]

        let weakVerbs = calculator.findWeakVerbs(
            practiceRecords: records,
            cards: cards,
            limit: 3
        )

        // Should return only top 3 weakest: ir (1.5), estar (1.8), ter (2.2)
        #expect(weakVerbs.count == 3)
        #expect(weakVerbs[0].verbId == "ir")
        #expect(weakVerbs[1].verbId == "estar")
        #expect(weakVerbs[2].verbId == "ter")
    }

    @Test("findWeakVerbs handles when fewer verbs than limit")
    func weakVerbsFewerThanLimit() {
        let calculator = DefaultStatsCalculator()
        let cards = [
            makeTestCard(id: "falar-presente", verbId: "falar", tense: .presente),
            makeTestCard(id: "estar-presente", verbId: "estar", tense: .presente)
        ]
        let records = [
            makeTestRecord(cardId: "falar-presente", easeFactor: 2.5),
            makeTestRecord(cardId: "estar-presente", easeFactor: 1.8)
        ]

        let weakVerbs = calculator.findWeakVerbs(
            practiceRecords: records,
            cards: cards,
            limit: 10
        )

        // Should return all 2 verbs even though limit is 10
        #expect(weakVerbs.count == 2)
        #expect(weakVerbs[0].verbId == "estar")
        #expect(weakVerbs[1].verbId == "falar")
    }

    @Test("findWeakVerbs returns correct verb IDs not card IDs")
    func weakVerbsReturnsVerbIds() {
        let calculator = DefaultStatsCalculator()
        let cards = [
            // Multiple cards with same verbId
            makeTestCard(id: "card1-presente", verbId: "falar", tense: .presente),
            makeTestCard(id: "card2-pp", verbId: "falar", tense: .preteritoPerfeito),
            makeTestCard(id: "card3-presente", verbId: "estar", tense: .presente)
        ]
        let records = [
            makeTestRecord(cardId: "card1-presente", easeFactor: 2.0),
            makeTestRecord(cardId: "card2-pp", easeFactor: 2.4),
            makeTestRecord(cardId: "card3-presente", easeFactor: 1.8)
        ]

        let weakVerbs = calculator.findWeakVerbs(
            practiceRecords: records,
            cards: cards,
            limit: 2
        )

        // Should return verb IDs, not card IDs
        #expect(weakVerbs.contains(where: { $0.verbId == "falar" }))
        #expect(weakVerbs.contains(where: { $0.verbId == "estar" }))
        #expect(!weakVerbs.contains(where: { $0.verbId == "card1-presente" }))
        #expect(!weakVerbs.contains(where: { $0.verbId == "card2-pp" }))
        #expect(!weakVerbs.contains(where: { $0.verbId == "card3-presente" }))
    }

    @Test("findWeakVerbs handles cards without practice records")
    func weakVerbsSkipsUnpracticedCards() {
        let calculator = DefaultStatsCalculator()
        let cards = [
            makeTestCard(id: "falar-presente", verbId: "falar", tense: .presente),
            makeTestCard(id: "estar-presente", verbId: "estar", tense: .presente),
            makeTestCard(id: "ter-presente", verbId: "ter", tense: .presente)
        ]
        let records = [
            // Only 2 cards have records
            makeTestRecord(cardId: "falar-presente", easeFactor: 2.5),
            makeTestRecord(cardId: "estar-presente", easeFactor: 1.8)
        ]

        let weakVerbs = calculator.findWeakVerbs(
            practiceRecords: records,
            cards: cards,
            limit: 5
        )

        // Should only return verbs with practice records
        #expect(weakVerbs.count == 2)
        #expect(weakVerbs.contains(where: { $0.verbId == "falar" }))
        #expect(weakVerbs.contains(where: { $0.verbId == "estar" }))
        #expect(!weakVerbs.contains(where: { $0.verbId == "ter" }))
    }

    @Test("findWeakVerbs returns empty array for empty cards list")
    func weakVerbsEmptyCardsList() {
        let calculator = DefaultStatsCalculator()
        let cards: [ConjugationCard] = []
        let records: [PracticeRecord] = []

        let weakVerbs = calculator.findWeakVerbs(
            practiceRecords: records,
            cards: cards,
            limit: 5
        )

        #expect(weakVerbs.isEmpty)
    }

    @Test("findWeakVerbs with limit of zero returns empty array")
    func weakVerbsZeroLimit() {
        let calculator = DefaultStatsCalculator()
        let cards = [
            makeTestCard(id: "falar-presente", verbId: "falar", tense: .presente)
        ]
        let records = [
            makeTestRecord(cardId: "falar-presente", easeFactor: 2.5)
        ]

        let weakVerbs = calculator.findWeakVerbs(
            practiceRecords: records,
            cards: cards,
            limit: 0
        )

        #expect(weakVerbs.isEmpty)
    }

    // MARK: - Overall Mastery Calculation Tests

    @Test("calculateOverallMastery returns 0 for empty card list")
    func overallMasteryEmptyCards() {
        let calculator = DefaultStatsCalculator()
        let cards: [ConjugationCard] = []
        let records: [PracticeRecord] = []

        let mastery = calculator.calculateOverallMastery(
            practiceRecords: records,
            cards: cards
        )

        #expect(mastery == 0.0)
    }

    @Test("calculateOverallMastery returns 0 when no cards are mastered")
    func overallMasteryNoMastery() {
        let calculator = DefaultStatsCalculator()
        let cards = [
            makeTestCard(id: "falar-presente", verbId: "falar", tense: .presente),
            makeTestCard(id: "comer-presente", verbId: "comer", tense: .presente),
            makeTestCard(id: "dormir-presente", verbId: "dormir", tense: .presente)
        ]
        let records = [
            makeTestRecord(cardId: "falar-presente", interval: 1),
            makeTestRecord(cardId: "comer-presente", interval: 6),
            makeTestRecord(cardId: "dormir-presente", interval: 14)
        ]

        let mastery = calculator.calculateOverallMastery(
            practiceRecords: records,
            cards: cards
        )

        #expect(mastery == 0.0)
    }

    @Test("calculateOverallMastery returns 100 when all cards are mastered")
    func overallMasteryFullMastery() {
        let calculator = DefaultStatsCalculator()
        let cards = [
            makeTestCard(id: "falar-presente", verbId: "falar", tense: .presente),
            makeTestCard(id: "comer-presente", verbId: "comer", tense: .presente)
        ]
        let records = [
            makeTestRecord(cardId: "falar-presente", interval: 21),
            makeTestRecord(cardId: "comer-presente", interval: 35)
        ]

        let mastery = calculator.calculateOverallMastery(
            practiceRecords: records,
            cards: cards
        )

        #expect(mastery == 100.0)
    }

    @Test("calculateOverallMastery calculates correct percentage for partial mastery")
    func overallMasteryPartial() {
        let calculator = DefaultStatsCalculator()
        let cards = [
            makeTestCard(id: "falar-presente", verbId: "falar", tense: .presente),
            makeTestCard(id: "comer-presente", verbId: "comer", tense: .presente),
            makeTestCard(id: "dormir-presente", verbId: "dormir", tense: .presente),
            makeTestCard(id: "vir-presente", verbId: "vir", tense: .presente)
        ]
        let records = [
            makeTestRecord(cardId: "falar-presente", interval: 21),  // Mastered
            makeTestRecord(cardId: "comer-presente", interval: 6),   // Not mastered
            makeTestRecord(cardId: "dormir-presente", interval: 35), // Mastered
            makeTestRecord(cardId: "vir-presente", interval: 1)      // Not mastered
        ]

        let mastery = calculator.calculateOverallMastery(
            practiceRecords: records,
            cards: cards
        )

        // 2 mastered out of 4 = 50%
        #expect(mastery == 50.0)
    }

    @Test("calculateOverallMastery treats cards without records as not mastered")
    func overallMasteryMissingRecords() {
        let calculator = DefaultStatsCalculator()
        let cards = [
            makeTestCard(id: "falar-presente", verbId: "falar", tense: .presente),
            makeTestCard(id: "comer-presente", verbId: "comer", tense: .presente),
            makeTestCard(id: "dormir-presente", verbId: "dormir", tense: .presente)
        ]
        let records = [
            makeTestRecord(cardId: "falar-presente", interval: 21)  // Only one mastered
        ]

        let mastery = calculator.calculateOverallMastery(
            practiceRecords: records,
            cards: cards
        )

        // 1 mastered out of 3 = 33.33%
        #expect(abs(mastery - 33.33) < 0.01)
    }

    @Test("calculateOverallMastery uses interval >= 21 threshold")
    func overallMasteryThreshold() {
        let calculator = DefaultStatsCalculator()
        let cards = [
            makeTestCard(id: "card-20", verbId: "verb1", tense: .presente),
            makeTestCard(id: "card-21", verbId: "verb2", tense: .presente),
            makeTestCard(id: "card-22", verbId: "verb3", tense: .presente)
        ]
        let records = [
            makeTestRecord(cardId: "card-20", interval: 20),  // Not mastered (below threshold)
            makeTestRecord(cardId: "card-21", interval: 21),  // Mastered (at threshold)
            makeTestRecord(cardId: "card-22", interval: 22)   // Mastered (above threshold)
        ]

        let mastery = calculator.calculateOverallMastery(
            practiceRecords: records,
            cards: cards
        )

        // 2 mastered out of 3 = 66.67%
        #expect(abs(mastery - 66.67) < 0.01)
    }

    // MARK: - Vocabulary Mastery Calculation Tests

    func makeTestVocabCard(
        id: String = "casa-001",
        baseWord: String = "casa",
        gender: Gender = .feminine,
        cefrLevel: CEFRLevel = .a1
    ) -> VocabCard {
        VocabCard(
            id: id,
            baseWord: baseWord,
            gender: gender,
            cefrLevel: cefrLevel,
            meanings: [VocabMeaning(english: "house", cefrLevel: .a1)]
        )
    }

    func makeVocabRecord(
        cardId: String = "casa-001",
        easeFactor: Double = 2.5,
        interval: Int = 0,
        lastPracticedDate: Date? = nil
    ) -> PracticeRecord {
        var record = PracticeRecord(
            cardId: cardId,
            cardType: .vocabulary,
            isIrregular: false
        )
        record.easeFactor = easeFactor
        record.interval = interval
        record.lastPracticedDate = lastPracticedDate
        return record
    }

    @Test("calculateVocabMastery returns 0 for empty card list")
    func vocabMasteryEmptyCards() {
        let calculator = DefaultStatsCalculator()
        let cards: [VocabCard] = []
        let records: [PracticeRecord] = []

        let mastery = calculator.calculateVocabMastery(
            practiceRecords: records,
            vocabCards: cards
        )

        #expect(mastery == 0.0)
    }

    @Test("calculateVocabMastery returns 0 when no cards are mastered")
    func vocabMasteryNoMastery() {
        let calculator = DefaultStatsCalculator()
        let cards = [
            makeTestVocabCard(id: "casa-001", baseWord: "casa"),
            makeTestVocabCard(id: "carro-001", baseWord: "carro", gender: .masculine),
            makeTestVocabCard(id: "livro-001", baseWord: "livro", gender: .masculine)
        ]
        let records = [
            makeVocabRecord(cardId: "casa-001", interval: 1),
            makeVocabRecord(cardId: "carro-001", interval: 6),
            makeVocabRecord(cardId: "livro-001", interval: 14)
        ]

        let mastery = calculator.calculateVocabMastery(
            practiceRecords: records,
            vocabCards: cards
        )

        #expect(mastery == 0.0)
    }

    @Test("calculateVocabMastery returns 100 when all cards are mastered")
    func vocabMasteryFullMastery() {
        let calculator = DefaultStatsCalculator()
        let cards = [
            makeTestVocabCard(id: "casa-001", baseWord: "casa"),
            makeTestVocabCard(id: "carro-001", baseWord: "carro", gender: .masculine)
        ]
        let records = [
            makeVocabRecord(cardId: "casa-001", interval: 21),
            makeVocabRecord(cardId: "carro-001", interval: 35)
        ]

        let mastery = calculator.calculateVocabMastery(
            practiceRecords: records,
            vocabCards: cards
        )

        #expect(mastery == 100.0)
    }

    @Test("calculateVocabMastery calculates correct percentage for partial mastery")
    func vocabMasteryPartial() {
        let calculator = DefaultStatsCalculator()
        let cards = [
            makeTestVocabCard(id: "casa-001", baseWord: "casa"),
            makeTestVocabCard(id: "carro-001", baseWord: "carro", gender: .masculine),
            makeTestVocabCard(id: "livro-001", baseWord: "livro", gender: .masculine),
            makeTestVocabCard(id: "mesa-001", baseWord: "mesa")
        ]
        let records = [
            makeVocabRecord(cardId: "casa-001", interval: 21),  // Mastered
            makeVocabRecord(cardId: "carro-001", interval: 6),  // Not mastered
            makeVocabRecord(cardId: "livro-001", interval: 35), // Mastered
            makeVocabRecord(cardId: "mesa-001", interval: 1)    // Not mastered
        ]

        let mastery = calculator.calculateVocabMastery(
            practiceRecords: records,
            vocabCards: cards
        )

        // 2 mastered out of 4 = 50%
        #expect(mastery == 50.0)
    }

    @Test("calculateVocabMastery treats cards without records as not mastered")
    func vocabMasteryMissingRecords() {
        let calculator = DefaultStatsCalculator()
        let cards = [
            makeTestVocabCard(id: "casa-001", baseWord: "casa"),
            makeTestVocabCard(id: "carro-001", baseWord: "carro", gender: .masculine),
            makeTestVocabCard(id: "livro-001", baseWord: "livro", gender: .masculine)
        ]
        let records = [
            makeVocabRecord(cardId: "casa-001", interval: 21)  // Only one mastered
        ]

        let mastery = calculator.calculateVocabMastery(
            practiceRecords: records,
            vocabCards: cards
        )

        // 1 mastered out of 3 = 33.33%
        #expect(abs(mastery - 33.33) < 0.01)
    }

    @Test("calculateVocabMastery uses interval >= 21 threshold")
    func vocabMasteryThreshold() {
        let calculator = DefaultStatsCalculator()
        let cards = [
            makeTestVocabCard(id: "card-20", baseWord: "word1"),
            makeTestVocabCard(id: "card-21", baseWord: "word2"),
            makeTestVocabCard(id: "card-22", baseWord: "word3")
        ]
        let records = [
            makeVocabRecord(cardId: "card-20", interval: 20),  // Not mastered (below threshold)
            makeVocabRecord(cardId: "card-21", interval: 21),  // Mastered (at threshold)
            makeVocabRecord(cardId: "card-22", interval: 22)   // Mastered (above threshold)
        ]

        let mastery = calculator.calculateVocabMastery(
            practiceRecords: records,
            vocabCards: cards
        )

        // 2 mastered out of 3 = 66.67%
        #expect(abs(mastery - 66.67) < 0.01)
    }

    @Test("calculateVocabMastery only considers vocabulary card records")
    func vocabMasteryOnlyVocabRecords() {
        let calculator = DefaultStatsCalculator()
        let cards = [
            makeTestVocabCard(id: "casa-001", baseWord: "casa"),
            makeTestVocabCard(id: "carro-001", baseWord: "carro", gender: .masculine)
        ]
        // Include a conjugation record that happens to match a vocab card ID
        var conjRecord = PracticeRecord(cardId: "casa-001", cardType: .conjugation, isIrregular: false)
        conjRecord.interval = 30  // Would be mastered if considered

        let records = [
            conjRecord,  // This should be ignored for vocab mastery
            makeVocabRecord(cardId: "carro-001", interval: 21)  // Mastered
        ]

        let mastery = calculator.calculateVocabMastery(
            practiceRecords: records,
            vocabCards: cards
        )

        // Only carro-001 is mastered (1 out of 2 = 50%)
        #expect(mastery == 50.0)
    }

    // MARK: - Conjugation Mastery Calculation Tests (alias for overall)

    @Test("calculateConjugationMastery returns same result as calculateOverallMastery")
    func conjugationMasterySameAsOverall() {
        let calculator = DefaultStatsCalculator()
        let cards = [
            makeTestCard(id: "falar-presente", verbId: "falar", tense: .presente),
            makeTestCard(id: "comer-presente", verbId: "comer", tense: .presente),
            makeTestCard(id: "dormir-presente", verbId: "dormir", tense: .presente)
        ]
        let records = [
            makeTestRecord(cardId: "falar-presente", interval: 21),
            makeTestRecord(cardId: "comer-presente", interval: 6),
            makeTestRecord(cardId: "dormir-presente", interval: 14)
        ]

        let conjugationMastery = calculator.calculateConjugationMastery(
            practiceRecords: records,
            cards: cards
        )

        let overallMastery = calculator.calculateOverallMastery(
            practiceRecords: records,
            cards: cards
        )

        // Should be equivalent
        #expect(conjugationMastery == overallMastery)
    }
}
