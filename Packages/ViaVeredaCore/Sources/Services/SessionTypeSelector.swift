import Foundation

/// The type of practice session.
public enum SessionType: String, Codable, Sendable, Equatable {
    case conjugation
    case vocabulary
}

/// A recommendation for which session type to practice, based on due card analysis.
public struct SessionTypeRecommendation: Sendable, Equatable {
    /// The recommended session type based on the most overdue card.
    public let recommendedType: SessionType

    /// Number of due conjugation cards.
    public let conjugationDueCount: Int

    /// Number of due vocabulary cards.
    public let vocabularyDueCount: Int

    /// The oldest due date from conjugation cards (nil if no due cards).
    public let oldestConjugationDueDate: Date?

    /// The oldest due date from vocabulary cards (nil if no due cards).
    public let oldestVocabularyDueDate: Date?

    public init(
        recommendedType: SessionType,
        conjugationDueCount: Int,
        vocabularyDueCount: Int,
        oldestConjugationDueDate: Date? = nil,
        oldestVocabularyDueDate: Date? = nil
    ) {
        self.recommendedType = recommendedType
        self.conjugationDueCount = conjugationDueCount
        self.vocabularyDueCount = vocabularyDueCount
        self.oldestConjugationDueDate = oldestConjugationDueDate
        self.oldestVocabularyDueDate = oldestVocabularyDueDate
    }
}

/// Selects the optimal session type by comparing due cards from conjugation and vocabulary.
///
/// The selector compares the oldest due date from each card type and recommends
/// the session type with the most overdue card. Users can manually override
/// this recommendation. Only enabled practice types are considered.
///
/// Usage:
/// ```swift
/// let selector = SessionTypeSelector(
///     conjugationCards: conjugationCards,
///     vocabCards: vocabCards,
///     records: practiceRecords,
///     settings: userSettings
/// )
/// let recommendation = selector.recommend()
/// // Use recommendation.recommendedType or allow user override
/// ```
public struct SessionTypeSelector: Sendable {
    private let conjugationCards: [ConjugationCard]
    private let vocabCards: [VocabCard]
    private let records: [String: PracticeRecord]
    private let settings: UserSettings

    /// Creates a session type selector.
    ///
    /// - Parameters:
    ///   - conjugationCards: All available conjugation cards
    ///   - vocabCards: All available vocabulary cards
    ///   - records: Practice records keyed by card ID
    ///   - settings: User settings containing practice type preferences
    public init(
        conjugationCards: [ConjugationCard],
        vocabCards: [VocabCard],
        records: [String: PracticeRecord],
        settings: UserSettings
    ) {
        self.conjugationCards = conjugationCards
        self.vocabCards = vocabCards
        self.records = records
        self.settings = settings
    }

    /// Generates a recommendation for which session type to practice.
    ///
    /// Compares the oldest due date from conjugation cards vs vocabulary cards.
    /// The session type with the most overdue card (oldest due date) is recommended.
    /// Only enabled practice types are considered based on user settings.
    ///
    /// If neither type has due cards, defaults to conjugation.
    /// If only one type has due cards, that type is recommended.
    /// If both have due cards, the one with the older due date wins.
    ///
    /// - Returns: A recommendation including the suggested type and due counts
    public func recommend() -> SessionTypeRecommendation {
        let conjugationAnalysis = analyzeConjugationCards()
        let vocabAnalysis = analyzeVocabCards()

        // Filter analysis based on enabled practice types
        let effectiveConjugationAnalysis = settings.conjugationPracticeEnabled
            ? conjugationAnalysis
            : CardAnalysis(dueCount: 0, oldestDueDate: nil)
        let effectiveVocabAnalysis = settings.vocabularyPracticeEnabled
            ? vocabAnalysis
            : CardAnalysis(dueCount: 0, oldestDueDate: nil)

        let recommendedType = determineRecommendedType(
            conjugation: effectiveConjugationAnalysis,
            vocab: effectiveVocabAnalysis
        )

        // Return effective counts (filtered by settings)
        return SessionTypeRecommendation(
            recommendedType: recommendedType,
            conjugationDueCount: effectiveConjugationAnalysis.dueCount,
            vocabularyDueCount: effectiveVocabAnalysis.dueCount,
            oldestConjugationDueDate: effectiveConjugationAnalysis.oldestDueDate,
            oldestVocabularyDueDate: effectiveVocabAnalysis.oldestDueDate
        )
    }

    /// Returns the count of due cards for a specific session type.
    /// Respects user settings - returns 0 for disabled practice types.
    ///
    /// - Parameter type: The session type to query
    /// - Returns: Number of due cards for that type (0 if type is disabled)
    public func dueCount(for type: SessionType) -> Int {
        switch type {
        case .conjugation:
            return settings.conjugationPracticeEnabled ? analyzeConjugationCards().dueCount : 0
        case .vocabulary:
            return settings.vocabularyPracticeEnabled ? analyzeVocabCards().dueCount : 0
        }
    }

    // MARK: - Private Helpers

    private struct CardAnalysis {
        let dueCount: Int
        let oldestDueDate: Date?
    }

    private func analyzeConjugationCards() -> CardAnalysis {
        var dueCount = 0
        var oldestDueDate: Date?

        for card in conjugationCards {
            guard let record = records[card.id], record.isDue else { continue }

            dueCount += 1

            if let dueDate = record.nextDueDate {
                if oldestDueDate == nil || dueDate < oldestDueDate! {
                    oldestDueDate = dueDate
                }
            }
        }

        return CardAnalysis(dueCount: dueCount, oldestDueDate: oldestDueDate)
    }

    private func analyzeVocabCards() -> CardAnalysis {
        var dueCount = 0
        var oldestDueDate: Date?

        // Filter by user's CEFR level setting
        let eligibleLevels = settings.vocabMaxCEFRLevel.allLevelsUpToSelf

        for card in vocabCards {
            // Only count cards within user's CEFR level
            guard eligibleLevels.contains(card.cefrLevel) else { continue }
            guard let record = records[card.id], record.isDue else { continue }

            dueCount += 1

            if let dueDate = record.nextDueDate {
                if oldestDueDate == nil || dueDate < oldestDueDate! {
                    oldestDueDate = dueDate
                }
            }
        }

        return CardAnalysis(dueCount: dueCount, oldestDueDate: oldestDueDate)
    }

    private func determineRecommendedType(
        conjugation: CardAnalysis,
        vocab: CardAnalysis
    ) -> SessionType {
        // If neither has due cards, default based on enabled settings
        guard conjugation.dueCount > 0 || vocab.dueCount > 0 else {
            // Respect enabled settings when defaulting
            if settings.vocabularyPracticeEnabled && !settings.conjugationPracticeEnabled {
                return .vocabulary
            }
            // Default to conjugation if both enabled, only conjugation enabled, or neither enabled
            return .conjugation
        }

        // If only one has due cards, recommend that one
        if conjugation.dueCount > 0 && vocab.dueCount == 0 {
            return .conjugation
        }
        if vocab.dueCount > 0 && conjugation.dueCount == 0 {
            return .vocabulary
        }

        // Both have due cards - compare oldest due dates
        guard let conjugationOldest = conjugation.oldestDueDate,
              let vocabOldest = vocab.oldestDueDate else {
            // Fallback: if dates are missing, prefer the one with more due cards
            return conjugation.dueCount >= vocab.dueCount ? .conjugation : .vocabulary
        }

        // The type with the older (earlier) due date is more overdue
        return conjugationOldest <= vocabOldest ? .conjugation : .vocabulary
    }
}
