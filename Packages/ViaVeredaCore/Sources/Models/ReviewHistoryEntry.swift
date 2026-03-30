import Foundation

/// Represents a single review event for per-review tracking
public struct ReviewHistoryEntry: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let timestamp: Date
    public let cardId: String
    public let personKey: String
    public let wasCorrect: Bool
    public let responseTimeMs: Int?

    public init(
        id: String = UUID().uuidString,
        timestamp: Date = Date(),
        cardId: String,
        personKey: String,
        wasCorrect: Bool,
        responseTimeMs: Int? = nil
    ) {
        self.id = id
        self.timestamp = timestamp
        self.cardId = cardId
        self.personKey = personKey
        self.wasCorrect = wasCorrect
        self.responseTimeMs = responseTimeMs
    }
}
