import Foundation
import SwiftData

/// SwiftData entity for persisting review history entries
@Model
public final class ReviewHistoryEntryEntity {
    @Attribute(.unique) public var id: String
    public var timestamp: Date
    public var cardId: String
    public var personKey: String
    public var wasCorrect: Bool
    public var responseTimeMs: Int?

    public init(from entry: ReviewHistoryEntry) {
        self.id = entry.id
        self.timestamp = entry.timestamp
        self.cardId = entry.cardId
        self.personKey = entry.personKey
        self.wasCorrect = entry.wasCorrect
        self.responseTimeMs = entry.responseTimeMs
    }

    public func toReviewHistoryEntry() -> ReviewHistoryEntry {
        ReviewHistoryEntry(
            id: id,
            timestamp: timestamp,
            cardId: cardId,
            personKey: personKey,
            wasCorrect: wasCorrect,
            responseTimeMs: responseTimeMs
        )
    }

    public func update(from entry: ReviewHistoryEntry) {
        self.timestamp = entry.timestamp
        self.cardId = entry.cardId
        self.personKey = entry.personKey
        self.wasCorrect = entry.wasCorrect
        self.responseTimeMs = entry.responseTimeMs
    }
}
