import Testing
import Foundation
@testable import ViaVeredaCore

@Suite("ProgressTracker Tests")
struct ProgressTrackerTests {

    // MARK: - Test Data Helpers

    func makeTestCard(isIrregular: Bool = false) -> ConjugationCard {
        let conjugations: [Person: String] = [
            .eu: "falo",
            .voce_ele_ela: "fala",
            .nos: "falamos",
            .voces_eles_elas: "falam"
        ]

        return ConjugationCard(
            id: "falar-presente",
            verbId: "falar",
            infinitive: "falar",
            tense: .presente,
            cefrLevel: .a1,
            isIrregular: isIrregular,
            isReflexive: false,
            sentenceTemplate: "____ português todos os dias.",
            conjugations: conjugations
        )
    }

    func makeTestRecord(isIrregular: Bool = false) -> PracticeRecord {
        return PracticeRecord(
            cardId: "falar-presente",
            cardType: .conjugation,
            isIrregular: isIrregular
        )
    }

    func makeCardResult(
        isCorrect: Bool,
        isFirstAttempt: Bool,
        timestamp: Date = Date()
    ) -> CardResult {
        return CardResult(
            cardId: "falar-presente",
            cardIndex: 0,
            person: .eu,
            subjectVariant: "eu",
            userAnswer: "falo",
            correctAnswer: "falo",
            isCorrect: isCorrect,
            isFirstAttempt: isFirstAttempt,
            timestamp: timestamp
        )
    }

    // MARK: - updateRecord() - First Attempt Tests

    @Test("updateRecord updates SM-2 on first attempt when correct")
    func updateRecordFirstAttemptCorrect() {
        let tracker = DefaultProgressTracker()
        let card = makeTestCard()
        let record = makeTestRecord()
        let timestamp = Date()
        let result = makeCardResult(isCorrect: true, isFirstAttempt: true, timestamp: timestamp)

        let updated = tracker.updateRecord(record, cardResult: result, card: card)

        // Verify SM-2 updates for first repetition
        #expect(updated.repetitions == 1)
        #expect(updated.interval == 1)
        #expect(updated.easeFactor == 2.6) // 2.5 + 0.1
        #expect(updated.lastPracticedDate == timestamp)

        // Verify next due date is set (1 day from now)
        let expectedDueDate = Calendar.current.date(byAdding: .day, value: 1, to: timestamp)
        #expect(updated.nextDueDate == expectedDueDate)
    }

    @Test("updateRecord updates SM-2 on first attempt when incorrect")
    func updateRecordFirstAttemptIncorrect() {
        let tracker = DefaultProgressTracker()
        let card = makeTestCard()
        var record = makeTestRecord()
        record.repetitions = 3
        record.interval = 10
        record.easeFactor = 2.5

        let timestamp = Date()
        let result = makeCardResult(isCorrect: false, isFirstAttempt: true, timestamp: timestamp)

        let updated = tracker.updateRecord(record, cardResult: result, card: card)

        // Verify reset on incorrect answer
        #expect(updated.repetitions == 0)
        #expect(updated.interval == 1)
        #expect(updated.easeFactor == 2.3) // 2.5 - 0.2
        #expect(updated.lastPracticedDate == timestamp)

        // Verify next due date is set (1 day from now)
        let expectedDueDate = Calendar.current.date(byAdding: .day, value: 1, to: timestamp)
        #expect(updated.nextDueDate == expectedDueDate)
    }

    @Test("updateRecord does NOT update SM-2 on second attempt")
    func updateRecordSecondAttempt() {
        let tracker = DefaultProgressTracker()
        let card = makeTestCard()
        var record = makeTestRecord()
        record.repetitions = 2
        record.interval = 6
        record.easeFactor = 2.5
        record.lastPracticedDate = Date().addingTimeInterval(-86400) // 1 day ago
        record.nextDueDate = Date().addingTimeInterval(86400) // 1 day from now

        let result = makeCardResult(isCorrect: true, isFirstAttempt: false)

        let updated = tracker.updateRecord(record, cardResult: result, card: card)

        // Verify SM-2 values remain unchanged
        #expect(updated.repetitions == record.repetitions)
        #expect(updated.interval == record.interval)
        #expect(updated.easeFactor == record.easeFactor)
        #expect(updated.lastPracticedDate == record.lastPracticedDate)
        #expect(updated.nextDueDate == record.nextDueDate)
    }

    @Test("updateRecord advances through SM-2 intervals correctly")
    func updateRecordSM2Progression() {
        let tracker = DefaultProgressTracker()
        let card = makeTestCard()
        var record = makeTestRecord()

        // First correct answer: repetitions = 1, interval = 1
        let result1 = makeCardResult(isCorrect: true, isFirstAttempt: true)
        record = tracker.updateRecord(record, cardResult: result1, card: card)
        #expect(record.repetitions == 1)
        #expect(record.interval == 1)

        // Second correct answer: repetitions = 2, interval = 6
        let result2 = makeCardResult(isCorrect: true, isFirstAttempt: true)
        record = tracker.updateRecord(record, cardResult: result2, card: card)
        #expect(record.repetitions == 2)
        #expect(record.interval == 6)

        // Third correct answer: interval = 6 * easeFactor
        let result3 = makeCardResult(isCorrect: true, isFirstAttempt: true)
        let easeFactorBefore = record.easeFactor
        record = tracker.updateRecord(record, cardResult: result3, card: card)
        #expect(record.repetitions == 3)
        let expectedInterval = Int(round(6.0 * easeFactorBefore))
        #expect(record.interval == expectedInterval)
    }

    @Test("updateRecord caps interval at 365 days")
    func updateRecordCapsInterval() {
        let tracker = DefaultProgressTracker()
        let card = makeTestCard()
        var record = makeTestRecord()
        record.repetitions = 10
        record.interval = 200
        record.easeFactor = 3.0 // Max ease factor

        let result = makeCardResult(isCorrect: true, isFirstAttempt: true)
        let updated = tracker.updateRecord(record, cardResult: result, card: card)

        // Verify interval is capped at 365
        #expect(updated.interval <= 365)
        #expect(updated.interval == 365)
    }

    @Test("updateRecord increases ease factor on correct, capped at 3.0")
    func updateRecordEaseFactorIncrease() {
        let tracker = DefaultProgressTracker()
        let card = makeTestCard()
        var record = makeTestRecord()
        record.easeFactor = 2.95

        let result = makeCardResult(isCorrect: true, isFirstAttempt: true)
        let updated = tracker.updateRecord(record, cardResult: result, card: card)

        // Ease factor should be capped at 3.0
        #expect(updated.easeFactor == 3.0)
    }

    @Test("updateRecord decreases ease factor on incorrect, minimum 1.3")
    func updateRecordEaseFactorDecrease() {
        let tracker = DefaultProgressTracker()
        let card = makeTestCard()
        var record = makeTestRecord()
        record.easeFactor = 1.4

        let result = makeCardResult(isCorrect: false, isFirstAttempt: true)
        let updated = tracker.updateRecord(record, cardResult: result, card: card)

        // Ease factor should be capped at 1.3 minimum
        #expect(updated.easeFactor == 1.3)
    }

    // MARK: - Irregular Verb Tests

    @Test("updateRecord sets irregular verb ease factor to 1.8")
    func updateRecordIrregularVerbEaseFactor() {
        let record = makeTestRecord(isIrregular: true)

        // Verify initial ease factor for irregular verb
        #expect(record.easeFactor == 1.8)
        #expect(record.isIrregularVerb == true)
    }

    @Test("updateRecord sets regular verb ease factor to 2.5")
    func updateRecordRegularVerbEaseFactor() {
        let record = makeTestRecord(isIrregular: false)

        // Verify initial ease factor for regular verb
        #expect(record.easeFactor == 2.5)
        #expect(record.isIrregularVerb == false)
    }

    // MARK: - updatePersonMistakes() Tests

    @Test("updatePersonMistakes increments count for incorrect answers")
    func updatePersonMistakesIncrementsOnIncorrect() {
        let tracker = DefaultProgressTracker()
        var record = makeTestRecord()

        // Test incrementing for each person
        let persons: [(Person, String)] = [
            (.eu, "eu"),
            (.voce_ele_ela, "voce_ele_ela"),
            (.nos, "nos"),
            (.voces_eles_elas, "voces_eles_elas")
        ]

        for (person, key) in persons {
            record = tracker.updatePersonMistakes(record, person: person, wasIncorrect: true)
            #expect(record.personMistakeCounts[key] == 1)

            // Increment again
            record = tracker.updatePersonMistakes(record, person: person, wasIncorrect: true)
            #expect(record.personMistakeCounts[key] == 2)
        }
    }

    @Test("updatePersonMistakes does not change count for correct answers")
    func updatePersonMistakesNoChangeOnCorrect() {
        let tracker = DefaultProgressTracker()
        var record = makeTestRecord()

        // Set initial mistake count
        record.personMistakeCounts["eu"] = 3

        // Correct answer should not change count
        record = tracker.updatePersonMistakes(record, person: .eu, wasIncorrect: false)
        #expect(record.personMistakeCounts["eu"] == 3)
    }

    @Test("updatePersonMistakes handles zero initial count")
    func updatePersonMistakesHandlesZeroCount() {
        let tracker = DefaultProgressTracker()
        let record = makeTestRecord()

        // Verify no initial count
        #expect(record.personMistakeCounts["eu"] == nil)

        // First mistake should set count to 1
        let updated = tracker.updatePersonMistakes(record, person: .eu, wasIncorrect: true)
        #expect(updated.personMistakeCounts["eu"] == 1)
    }

}
