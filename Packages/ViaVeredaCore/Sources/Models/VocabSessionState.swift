import Foundation

// MARK: - VocabSessionPhase

/// The phase of a vocabulary practice session.
///
/// Vocabulary sessions flow through these phases:
/// 1. `ptToEn`: Portuguese to English (see the Portuguese word, recall English meaning)
/// 2. `masteryPtToEn`: Review incorrect PT→EN cards until all are correct
/// 3. `enToPt`: English to Portuguese (see the English meaning, recall Portuguese word)
/// 4. `masteryEnToPt`: Review incorrect EN→PT cards until all are correct
/// 5. `complete`: Session finished
public enum VocabSessionPhase: Sendable, Equatable {
    case ptToEn
    case masteryPtToEn
    case enToPt
    case masteryEnToPt
    case complete
}

// MARK: - VocabSessionState

/// State for a vocabulary practice session.
///
/// Tracks the current position within a set of vocabulary cards,
/// which cards have been answered incorrectly, and which meanings
/// have been partially revealed for progressive unlock.
public struct VocabSessionState: Sendable, Equatable {
    /// The vocabulary cards in this session
    public let cards: [VocabCard]

    /// The current phase of the session
    public var phase: VocabSessionPhase

    /// Index of the current card within the effective card set
    public var currentIndex: Int

    /// Indices of cards that were answered incorrectly and need mastery
    public var incorrectCardIndices: Set<Int>

    /// Tracks which meaning indices have been revealed for each card
    /// Key: card ID, Value: set of meaning indices that have been unlocked
    public var partialAnswers: [String: Set<Int>]

    /// The effective cards for the current phase
    public var effectiveCards: [VocabCard] {
        switch phase {
        case .ptToEn, .enToPt:
            return cards
        case .masteryPtToEn, .masteryEnToPt:
            return incorrectCardIndices.sorted().map { cards[$0] }
        case .complete:
            return []
        }
    }

    /// The current card being practiced, if any
    public var currentCard: VocabCard? {
        let effective = effectiveCards
        guard currentIndex < effective.count else { return nil }
        return effective[currentIndex]
    }

    public init(
        cards: [VocabCard],
        phase: VocabSessionPhase = .ptToEn,
        currentIndex: Int = 0,
        incorrectCardIndices: Set<Int> = [],
        partialAnswers: [String: Set<Int>] = [:]
    ) {
        self.cards = cards
        self.phase = phase
        self.currentIndex = currentIndex
        self.incorrectCardIndices = incorrectCardIndices
        self.partialAnswers = partialAnswers
    }
}
