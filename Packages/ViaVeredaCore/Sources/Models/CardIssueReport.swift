import Foundation

/// A report submitted by a user to flag an issue with a card's content.
///
/// Used for quality control - allows users to report problems like
/// incorrect translations, grammar issues, or confusing sentences.
public struct CardIssueReport: Codable, Sendable, Identifiable, Equatable {
    public let id: UUID
    public let cardId: String
    public let cardType: CardType
    public let comment: String?
    public let reportedAt: Date

    public init(
        id: UUID = UUID(),
        cardId: String,
        cardType: CardType,
        comment: String? = nil,
        reportedAt: Date = Date()
    ) {
        self.id = id
        self.cardId = cardId
        self.cardType = cardType
        self.comment = comment
        self.reportedAt = reportedAt
    }
}
