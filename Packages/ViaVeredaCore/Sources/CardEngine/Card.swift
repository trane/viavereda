import Foundation

public enum CardType: String, Codable, Sendable {
    case conjugation
    case vocabulary
}

public protocol Card: Identifiable, Sendable {
    var id: String { get }
    var cardType: CardType { get }
    var cefrLevel: CEFRLevel { get }
}
