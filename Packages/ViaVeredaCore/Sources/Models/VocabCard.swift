import Foundation

// MARK: - Gender

public enum Gender: String, Codable, Sendable, Equatable {
    case feminine
    case masculine
    case unknown

    /// The Portuguese definite article for this gender (empty for unknown/verbs)
    public var article: String {
        switch self {
        case .feminine: return "a"
        case .masculine: return "o"
        case .unknown: return ""
        }
    }
}

// MARK: - VocabMeaning

public struct VocabMeaning: Codable, Sendable, Equatable {
    public let english: String
    public let cefrLevel: CEFRLevel
    public let context: String?
    public let examples: [String]

    /// The English translation stripped of any parenthetical context.
    /// Use this for display; the full `english` field is used for validation.
    ///
    /// Examples:
    /// - "reins (for controlling a horse)" -> "reins"
    /// - "starter (sports player)" -> "starter"
    /// - "house" -> "house"
    public var displayEnglish: String {
        // Strip trailing parenthetical content: "reins (for controlling a horse)" -> "reins"
        // Pattern: text followed by space and opening parenthesis to end
        if let parenIndex = english.firstIndex(of: "(") {
            let beforeParen = english[..<parenIndex]
            return String(beforeParen).trimmingCharacters(in: .whitespaces)
        }
        return english
    }

    /// The normalized translation key for deduplication.
    /// Lowercased and trimmed for case-insensitive comparison.
    public var normalizedTranslation: String {
        displayEnglish.lowercased().trimmingCharacters(in: .whitespaces)
    }

    public init(
        english: String,
        cefrLevel: CEFRLevel,
        context: String? = nil,
        examples: [String] = []
    ) {
        self.english = english
        self.cefrLevel = cefrLevel
        self.context = context
        self.examples = examples
    }
}

// MARK: - VocabMeaning Deduplication

/// A merged meaning that combines multiple VocabMeaning instances with identical translations.
public struct MergedVocabMeaning: Sendable, Equatable {
    /// Combined context label (e.g., "fazer fundear / general")
    public let combinedContext: String

    /// The English translation (from the first meaning)
    public let translation: String

    /// All examples from the merged meanings
    public let examples: [String]

    /// The highest CEFR level among merged meanings
    public let cefrLevel: CEFRLevel

    /// The original meanings that were merged
    public let originalMeanings: [VocabMeaning]

    public init(
        combinedContext: String,
        translation: String,
        examples: [String],
        cefrLevel: CEFRLevel,
        originalMeanings: [VocabMeaning]
    ) {
        self.combinedContext = combinedContext
        self.translation = translation
        self.examples = examples
        self.cefrLevel = cefrLevel
        self.originalMeanings = originalMeanings
    }
}

extension Array where Element == VocabMeaning {
    /// Returns unique display translations while preserving order.
    /// Used for EN→PT prompts to avoid showing "tongue" twice.
    ///
    /// Example: ["tongue" (anatomy), "language" (linguistics), "tongue" (geography)]
    ///       → ["tongue", "language"]
    public var uniqueDisplayTranslations: [String] {
        var seen = Set<String>()
        return compactMap { meaning in
            let normalized = meaning.normalizedTranslation
            if seen.contains(normalized) {
                return nil
            }
            seen.insert(normalized)
            return meaning.displayEnglish
        }
    }

    /// Deduplicates meanings by their normalized English translation.
    ///
    /// When multiple meanings have the same English translation (normalized - stripped of
    /// parenthetical context, case-insensitive), they are merged into a single `MergedVocabMeaning`.
    /// This prevents redundant practice where the user would be asked to type the same answer
    /// multiple times for different contexts.
    ///
    /// Example: "ancorar" has meanings:
    /// - "fazer fundear" context → "to anchor"
    /// - "general" context → "to anchor"
    ///
    /// These are merged into one with combined label: "fazer fundear / general" → "to anchor"
    ///
    /// - Returns: Array of merged meanings, sorted by CEFR level (easiest first)
    public func deduplicatedByTranslation() -> [MergedVocabMeaning] {
        // Group meanings by their normalized translation
        var translationGroups: [String: [VocabMeaning]] = [:]

        for meaning in self {
            translationGroups[meaning.normalizedTranslation, default: []].append(meaning)
        }

        // Create one MergedVocabMeaning per unique translation
        return translationGroups.values.map { meanings in
            // Combine context labels from all meanings with the same translation
            let combinedContext = meanings
                .map { $0.context ?? "general" }
                .joined(separator: " / ")

            // Use the first meaning's translation as the representative
            let primaryMeaning = meanings[0]

            // Collect all examples from all merged meanings
            let allExamples = meanings.flatMap(\.examples)

            // Use the highest CEFR level among the merged meanings
            let maxCefrLevel = meanings.map(\.cefrLevel).max() ?? primaryMeaning.cefrLevel

            return MergedVocabMeaning(
                combinedContext: combinedContext,
                translation: primaryMeaning.english,
                examples: allExamples,
                cefrLevel: maxCefrLevel,
                originalMeanings: meanings
            )
        }
        .sorted { $0.cefrLevel < $1.cefrLevel } // Sort by CEFR level (easiest first)
    }
}

// MARK: - VocabCard

public struct VocabCard: Card, Codable, Sendable, Equatable, Identifiable {
    public let id: String
    public let baseWord: String
    public let gender: Gender
    public let cefrLevel: CEFRLevel
    public let meanings: [VocabMeaning]

    public var cardType: CardType { .vocabulary }

    /// The full Portuguese word with article (e.g., "a casa", "o carro")
    /// For unknown gender (verbs), returns just the base word.
    public var portuguese: String {
        let article = gender.article
        if article.isEmpty {
            return baseWord
        }
        return "\(article) \(baseWord)"
    }

    public init(
        id: String,
        baseWord: String,
        gender: Gender,
        cefrLevel: CEFRLevel,
        meanings: [VocabMeaning]
    ) {
        self.id = id
        self.baseWord = baseWord
        self.gender = gender
        self.cefrLevel = cefrLevel
        self.meanings = meanings
    }
}
