import Foundation

public enum CardType: String, Codable, Sendable {
    case conjugation
}

public protocol Card: Identifiable, Sendable {
    var id: String { get }
    var cardType: CardType { get }
    var cefrLevel: CEFRLevel { get }
}
