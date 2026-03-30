import Foundation

/// A type-erased card that can represent any card type in the system.
/// Prefer enum composition over protocol-based abstraction for type safety.
public enum AnyCard: Identifiable, Sendable, Equatable {
    case conjugation(ConjugationCard)
    case vocabulary(VocabCard)

    // MARK: - Identifiable

    public var id: String {
        switch self {
        case .conjugation(let card):
            return card.id
        case .vocabulary(let card):
            return card.id
        }
    }

    // MARK: - Common Properties

    public var cefrLevel: CEFRLevel {
        switch self {
        case .conjugation(let card):
            return card.cefrLevel
        case .vocabulary(let card):
            return card.cefrLevel
        }
    }

    public var cardType: CardType {
        switch self {
        case .conjugation:
            return .conjugation
        case .vocabulary:
            return .vocabulary
        }
    }
}
