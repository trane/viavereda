import Foundation

public enum SM2Algorithm {

    public static func processAnswer(record: inout PracticeRecord, correct: Bool) {
        let now = Date()
        record.lastPracticedDate = now

        if correct {
            processCorrectAnswer(record: &record, now: now)
        } else {
            processIncorrectAnswer(record: &record, now: now)
        }
    }

    private static func processCorrectAnswer(record: inout PracticeRecord, now: Date) {
        record.repetitions += 1

        // SM-2 interval calculation
        switch record.repetitions {
        case 1:
            record.interval = 1
        case 2:
            record.interval = 6
        default:
            let newInterval = Double(record.interval) * record.easeFactor
            // Cap at 365 days (1 year) to prevent overflow
            record.interval = min(Int(round(newInterval)), 365)
        }

        // Increase ease factor (max of 0.1 increase per correct)
        record.easeFactor = min(record.easeFactor + 0.1, 3.0)

        // Set next due date
        record.nextDueDate = Calendar.current.date(
            byAdding: .day,
            value: record.interval,
            to: now
        )
    }

    private static func processIncorrectAnswer(record: inout PracticeRecord, now: Date) {
        // Reset to beginning
        record.repetitions = 0
        record.interval = 1

        // Decrease ease factor (minimum 1.3)
        record.easeFactor = max(record.easeFactor - 0.2, 1.3)

        // Due tomorrow
        record.nextDueDate = Calendar.current.date(
            byAdding: .day,
            value: 1,
            to: now
        )
    }
}
