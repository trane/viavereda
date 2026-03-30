import Foundation

/// Result of a vocabulary card review for SM2 tracking.
///
/// Captures the essential information needed to update SM2 scheduling
/// for vocabulary cards. Note that vocabulary cards have bidirectional
/// review (PT→EN and EN→PT), so we track the direction in `reviewDirection`.
public struct VocabCardResult: Sendable, Equatable {
    public let cardId: String
    public let cardIndex: Int
    public let reviewDirection: VocabReviewDirection
    public let userAnswer: String
    public let correctAnswers: [String]
    public let isCorrect: Bool
    public let isFirstAttempt: Bool
    public let timestamp: Date

    public init(
        cardId: String,
        cardIndex: Int,
        reviewDirection: VocabReviewDirection,
        userAnswer: String,
        correctAnswers: [String],
        isCorrect: Bool,
        isFirstAttempt: Bool,
        timestamp: Date = Date()
    ) {
        self.cardId = cardId
        self.cardIndex = cardIndex
        self.reviewDirection = reviewDirection
        self.userAnswer = userAnswer
        self.correctAnswers = correctAnswers
        self.isCorrect = isCorrect
        self.isFirstAttempt = isFirstAttempt
        self.timestamp = timestamp
    }
}

/// Direction of vocabulary review.
///
/// Vocabulary cards are reviewed bidirectionally:
/// - `ptToEn`: See Portuguese word, recall English meaning(s)
/// - `enToPt`: See English meaning, recall Portuguese word
public enum VocabReviewDirection: String, Sendable, Equatable, Codable {
    case ptToEn
    case enToPt
}

/// Protocol for tracking vocabulary card progress with SM2 scheduling.
public protocol VocabProgressTracker: Sendable {
    /// Updates a practice record based on a vocabulary card result.
    ///
    /// SM2 scheduling is applied only on first attempts during each review direction.
    /// Mastery loop attempts (non-first attempts) don't affect SM2 scheduling.
    ///
    /// - Parameters:
    ///   - record: The current practice record
    ///   - cardResult: The result of the vocabulary review
    /// - Returns: Updated practice record with SM2 scheduling applied
    func updateRecord(_ record: PracticeRecord, cardResult: VocabCardResult) -> PracticeRecord
}

/// Default implementation of VocabProgressTracker using SM2 algorithm.
///
/// This implementation applies SM2 scheduling to vocabulary cards,
/// updating the practice record based on review results. SM2 updates
/// are only applied on first attempts to maintain proper spacing.
public struct DefaultVocabProgressTracker: VocabProgressTracker, Sendable {

    public init() {}

    public func updateRecord(
        _ record: PracticeRecord,
        cardResult: VocabCardResult
    ) -> PracticeRecord {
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
}
