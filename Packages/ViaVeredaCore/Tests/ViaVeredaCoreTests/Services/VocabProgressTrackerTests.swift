import Testing
import Foundation
@testable import ViaVeredaCore

@Suite("VocabProgressTracker Tests")
struct VocabProgressTrackerTests {

    // MARK: - Test Helpers

    func makeTestRecord(cardId: String = "test-vocab") -> PracticeRecord {
        PracticeRecord(cardId: cardId, cardType: .vocabulary)
    }

    func makeTestResult(
        cardId: String = "test-vocab",
        isCorrect: Bool,
        isFirstAttempt: Bool = true,
        direction: VocabReviewDirection = .ptToEn
    ) -> VocabCardResult {
        VocabCardResult(
            cardId: cardId,
            cardIndex: 0,
            reviewDirection: direction,
            userAnswer: isCorrect ? "correct" : "wrong",
            correctAnswers: ["correct"],
            isCorrect: isCorrect,
            isFirstAttempt: isFirstAttempt
        )
    }

    // MARK: - First Correct Answer Tests

    @Test("First correct answer sets interval to 1 day")
    func firstCorrectAnswerSetsIntervalToOne() {
        let tracker = DefaultVocabProgressTracker()
        let record = makeTestRecord()
        let result = makeTestResult(isCorrect: true)

        let updated = tracker.updateRecord(record, cardResult: result)

        #expect(updated.interval == 1)
        #expect(updated.repetitions == 1)
    }

    @Test("First correct answer increases ease factor")
    func firstCorrectAnswerIncreasesEaseFactor() {
        let tracker = DefaultVocabProgressTracker()
        let record = makeTestRecord()
        let initialEase = record.easeFactor
        let result = makeTestResult(isCorrect: true)

        let updated = tracker.updateRecord(record, cardResult: result)

        #expect(updated.easeFactor > initialEase)
    }

    @Test("First correct answer sets due date")
    func firstCorrectAnswerSetsDueDate() {
        let tracker = DefaultVocabProgressTracker()
        let record = makeTestRecord()
        let result = makeTestResult(isCorrect: true)

        let updated = tracker.updateRecord(record, cardResult: result)

        #expect(updated.nextDueDate != nil)
        #expect(updated.lastPracticedDate != nil)
    }

    // MARK: - Second Correct Answer Tests

    @Test("Second correct answer sets interval to 6 days")
    func secondCorrectAnswerSetsIntervalToSix() {
        let tracker = DefaultVocabProgressTracker()
        var record = makeTestRecord()

        // First correct
        let result1 = makeTestResult(isCorrect: true)
        record = tracker.updateRecord(record, cardResult: result1)

        // Second correct
        let result2 = makeTestResult(isCorrect: true)
        record = tracker.updateRecord(record, cardResult: result2)

        #expect(record.interval == 6)
        #expect(record.repetitions == 2)
    }

    // MARK: - Third+ Correct Answer Tests

    @Test("Third correct answer uses ease factor")
    func thirdCorrectAnswerUsesEaseFactor() {
        let tracker = DefaultVocabProgressTracker()
        var record = makeTestRecord()

        // Three correct answers
        for _ in 0..<3 {
            let result = makeTestResult(isCorrect: true)
            record = tracker.updateRecord(record, cardResult: result)
        }

        // interval = 6 * 2.6 = 15.6, rounded to 16
        #expect(record.interval >= 15)
        #expect(record.repetitions == 3)
    }

    // MARK: - Incorrect Answer Tests

    @Test("Incorrect answer resets interval to 1")
    func incorrectAnswerResetsInterval() {
        let tracker = DefaultVocabProgressTracker()
        var record = makeTestRecord()

        // Build up progress
        for _ in 0..<3 {
            let result = makeTestResult(isCorrect: true)
            record = tracker.updateRecord(record, cardResult: result)
        }

        let intervalBefore = record.interval
        #expect(intervalBefore > 1)

        // Miss it
        let incorrectResult = makeTestResult(isCorrect: false)
        record = tracker.updateRecord(record, cardResult: incorrectResult)

        #expect(record.interval == 1)
        #expect(record.repetitions == 0)
    }

    @Test("Incorrect answer decreases ease factor")
    func incorrectAnswerDecreasesEaseFactor() {
        let tracker = DefaultVocabProgressTracker()
        var record = makeTestRecord()

        let correctResult = makeTestResult(isCorrect: true)
        record = tracker.updateRecord(record, cardResult: correctResult)
        let easeBefore = record.easeFactor

        let incorrectResult = makeTestResult(isCorrect: false)
        record = tracker.updateRecord(record, cardResult: incorrectResult)

        #expect(record.easeFactor < easeBefore)
    }

    // MARK: - Ease Factor Bounds Tests

    @Test("Ease factor never goes below 1.3")
    func easeFactorMinimum() {
        let tracker = DefaultVocabProgressTracker()
        var record = makeTestRecord()

        // Many incorrect answers
        for _ in 0..<20 {
            let result = makeTestResult(isCorrect: false)
            record = tracker.updateRecord(record, cardResult: result)
        }

        #expect(record.easeFactor >= 1.3)
    }

    @Test("Ease factor never goes above 3.0")
    func easeFactorMaximum() {
        let tracker = DefaultVocabProgressTracker()
        var record = makeTestRecord()

        // Many correct answers
        for _ in 0..<50 {
            let result = makeTestResult(isCorrect: true)
            record = tracker.updateRecord(record, cardResult: result)
        }

        #expect(record.easeFactor <= 3.0)
    }

    // MARK: - First Attempt Only Tests

    @Test("Non-first attempt does not update SM2 scheduling")
    func nonFirstAttemptNoUpdate() {
        let tracker = DefaultVocabProgressTracker()
        var record = makeTestRecord()

        // First attempt - should update
        let firstResult = makeTestResult(isCorrect: true, isFirstAttempt: true)
        record = tracker.updateRecord(record, cardResult: firstResult)

        let intervalAfterFirst = record.interval
        let repetitionsAfterFirst = record.repetitions
        let easeAfterFirst = record.easeFactor

        // Non-first attempt - should NOT update
        let masteryResult = makeTestResult(isCorrect: true, isFirstAttempt: false)
        record = tracker.updateRecord(record, cardResult: masteryResult)

        #expect(record.interval == intervalAfterFirst)
        #expect(record.repetitions == repetitionsAfterFirst)
        #expect(record.easeFactor == easeAfterFirst)
    }

    @Test("Non-first attempt does not update timestamps")
    func nonFirstAttemptNoTimestampUpdate() {
        let tracker = DefaultVocabProgressTracker()
        var record = makeTestRecord()

        // First attempt
        let firstResult = makeTestResult(isCorrect: true, isFirstAttempt: true)
        record = tracker.updateRecord(record, cardResult: firstResult)

        let lastPracticedAfterFirst = record.lastPracticedDate

        // Wait a tiny bit to ensure timestamp difference
        Thread.sleep(forTimeInterval: 0.01)

        // Non-first attempt
        let masteryResult = makeTestResult(isCorrect: true, isFirstAttempt: false)
        record = tracker.updateRecord(record, cardResult: masteryResult)

        #expect(record.lastPracticedDate == lastPracticedAfterFirst)
    }

    // MARK: - Review Direction Tests

    @Test("PT to EN review direction is tracked in result")
    func ptToEnDirectionTracked() {
        let result = VocabCardResult(
            cardId: "test",
            cardIndex: 0,
            reviewDirection: .ptToEn,
            userAnswer: "house",
            correctAnswers: ["house", "home"],
            isCorrect: true,
            isFirstAttempt: true
        )

        #expect(result.reviewDirection == .ptToEn)
    }

    @Test("EN to PT review direction is tracked in result")
    func enToPtDirectionTracked() {
        let result = VocabCardResult(
            cardId: "test",
            cardIndex: 0,
            reviewDirection: .enToPt,
            userAnswer: "a casa",
            correctAnswers: ["a casa"],
            isCorrect: true,
            isFirstAttempt: true
        )

        #expect(result.reviewDirection == .enToPt)
    }

    // MARK: - Vocabulary Card Type Tests

    @Test("Vocabulary record has correct card type")
    func vocabRecordHasCorrectCardType() {
        let record = PracticeRecord(cardId: "vocab-test", cardType: .vocabulary)

        #expect(record.cardType == .vocabulary)
        #expect(record.id == "vocabulary-vocab-test")
    }

    @Test("Vocabulary record starts with default ease factor")
    func vocabRecordDefaultEaseFactor() {
        let record = PracticeRecord(cardId: "vocab-test", cardType: .vocabulary)

        // Default ease factor is 2.5 for non-irregular cards
        #expect(record.easeFactor == 2.5)
    }

    @Test("Vocabulary record starts as due")
    func vocabRecordStartsAsDue() {
        let record = PracticeRecord(cardId: "vocab-test", cardType: .vocabulary)

        // New cards (nil nextDueDate) are considered due
        #expect(record.isDue == true)
        #expect(record.nextDueDate == nil)
    }

    // MARK: - Interval Cap Tests

    @Test("Interval capped at 365 days")
    func intervalCappedAt365Days() {
        let tracker = DefaultVocabProgressTracker()
        var record = makeTestRecord()

        // Many correct answers to build up large interval
        for _ in 0..<100 {
            let result = makeTestResult(isCorrect: true)
            record = tracker.updateRecord(record, cardResult: result)
        }

        #expect(record.interval <= 365)
    }
}
