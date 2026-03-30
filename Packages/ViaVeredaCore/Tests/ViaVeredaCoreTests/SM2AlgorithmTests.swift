import Testing
import Foundation
@testable import ViaVeredaCore

@Suite("SM2 Algorithm Tests")
struct SM2AlgorithmTests {

    @Test("First correct answer sets interval to 1 day")
    func firstCorrectAnswer() {
        var record = PracticeRecord(cardId: "test", cardType: .conjugation)

        SM2Algorithm.processAnswer(record: &record, correct: true)

        #expect(record.interval == 1)
        #expect(record.repetitions == 1)
        #expect(record.easeFactor >= 2.5)
    }

    @Test("Second correct answer sets interval to 6 days")
    func secondCorrectAnswer() {
        var record = PracticeRecord(cardId: "test", cardType: .conjugation)

        SM2Algorithm.processAnswer(record: &record, correct: true)
        SM2Algorithm.processAnswer(record: &record, correct: true)

        #expect(record.interval == 6)
        #expect(record.repetitions == 2)
    }

    @Test("Third correct answer uses ease factor")
    func thirdCorrectAnswer() {
        var record = PracticeRecord(cardId: "test", cardType: .conjugation)

        SM2Algorithm.processAnswer(record: &record, correct: true)
        SM2Algorithm.processAnswer(record: &record, correct: true)
        SM2Algorithm.processAnswer(record: &record, correct: true)

        // interval = 6 * 2.6 = 15.6, rounded to 16
        #expect(record.interval >= 15)
        #expect(record.repetitions == 3)
    }

    @Test("Correct answer increases ease factor")
    func correctIncreasesEase() {
        var record = PracticeRecord(cardId: "test", cardType: .conjugation)
        let initialEase = record.easeFactor

        SM2Algorithm.processAnswer(record: &record, correct: true)

        #expect(record.easeFactor > initialEase)
    }

    @Test("Next due date is set after correct answer")
    func setsDueDate() {
        var record = PracticeRecord(cardId: "test", cardType: .conjugation)

        SM2Algorithm.processAnswer(record: &record, correct: true)

        #expect(record.nextDueDate != nil)
        #expect(record.lastPracticedDate != nil)
    }

    @Test("Incorrect answer resets interval to 1")
    func incorrectResetsInterval() {
        var record = PracticeRecord(cardId: "test", cardType: .conjugation)

        // Build up some progress
        SM2Algorithm.processAnswer(record: &record, correct: true)
        SM2Algorithm.processAnswer(record: &record, correct: true)
        SM2Algorithm.processAnswer(record: &record, correct: true)

        let intervalBefore = record.interval
        #expect(intervalBefore > 1)

        // Miss it
        SM2Algorithm.processAnswer(record: &record, correct: false)

        #expect(record.interval == 1)
        #expect(record.repetitions == 0)
    }

    @Test("Incorrect answer decreases ease factor")
    func incorrectDecreasesEase() {
        var record = PracticeRecord(cardId: "test", cardType: .conjugation)

        SM2Algorithm.processAnswer(record: &record, correct: true)
        let easeBefore = record.easeFactor

        SM2Algorithm.processAnswer(record: &record, correct: false)

        #expect(record.easeFactor < easeBefore)
    }

    @Test("Ease factor never goes below 1.3")
    func easeFactorMinimum() {
        var record = PracticeRecord(cardId: "test", cardType: .conjugation)

        // Many incorrect answers
        for _ in 0..<20 {
            SM2Algorithm.processAnswer(record: &record, correct: false)
        }

        #expect(record.easeFactor >= 1.3)
    }

    @Test("Ease factor never goes above 3.0")
    func easeFactorMaximum() {
        var record = PracticeRecord(cardId: "test", cardType: .conjugation)

        // Many correct answers
        for _ in 0..<50 {
            SM2Algorithm.processAnswer(record: &record, correct: true)
        }

        #expect(record.easeFactor <= 3.0)
    }
}
