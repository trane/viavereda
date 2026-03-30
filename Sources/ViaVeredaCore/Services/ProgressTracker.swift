import Foundation

public struct CardResult: Sendable, Equatable {
    public let cardId: String
    public let cardIndex: Int
    public let person: Person
    public let subjectVariant: String
    public let userAnswer: String
    public let correctAnswer: String
    public let isCorrect: Bool
    public let isFirstAttempt: Bool
    public let timestamp: Date

    public init(
        cardId: String,
        cardIndex: Int,
        person: Person,
        subjectVariant: String,
        userAnswer: String,
        correctAnswer: String,
        isCorrect: Bool,
        isFirstAttempt: Bool,
        timestamp: Date = Date()
    ) {
        self.cardId = cardId
        self.cardIndex = cardIndex
        self.person = person
        self.subjectVariant = subjectVariant
        self.userAnswer = userAnswer
        self.correctAnswer = correctAnswer
        self.isCorrect = isCorrect
        self.isFirstAttempt = isFirstAttempt
        self.timestamp = timestamp
    }
}

public protocol ProgressTracker: Sendable {
    func updateRecord(_ record: PracticeRecord, cardResult: CardResult,
                     card: ConjugationCard) -> PracticeRecord
    func updatePersonMistakes(_ record: PracticeRecord, person: Person,
                             wasIncorrect: Bool) -> PracticeRecord
}

public struct DefaultProgressTracker: ProgressTracker, Sendable {
    public init() {}

    public func updateRecord(_ record: PracticeRecord, cardResult: CardResult,
                            card: ConjugationCard) -> PracticeRecord {
        var updated = record

        // SM-2 updates only on first attempt
        if cardResult.isFirstAttempt {
            updated.lastPracticedDate = cardResult.timestamp

            if cardResult.isCorrect {
                updated.repetitions += 1

                // SM-2 interval calculation
                switch updated.repetitions {
                case 1:
                    updated.interval = 1
                case 2:
                    updated.interval = 6
                default:
                    let newInterval = Double(updated.interval) * updated.easeFactor
                    // Cap at 365 days (1 year) to prevent overflow
                    updated.interval = min(Int(round(newInterval)), 365)
                }

                // Increase ease factor (max of 0.1 increase per correct)
                updated.easeFactor = min(updated.easeFactor + 0.1, 3.0)
            } else {
                // Reset to beginning on incorrect answer
                updated.repetitions = 0
                updated.interval = 1

                // Decrease ease factor (minimum 1.3)
                updated.easeFactor = max(updated.easeFactor - 0.2, 1.3)
            }

            // Set next due date
            updated.nextDueDate = Calendar.current.date(
                byAdding: .day,
                value: updated.interval,
                to: cardResult.timestamp
            )
        }

        return updated
    }

    public func updatePersonMistakes(_ record: PracticeRecord, person: Person,
                                    wasIncorrect: Bool) -> PracticeRecord {
        var updated = record

        if wasIncorrect {
            let key = person.rawValue
            let count = updated.personMistakeCounts[key] ?? 0
            updated.personMistakeCounts[key] = count + 1
        }

        return updated
    }
}
