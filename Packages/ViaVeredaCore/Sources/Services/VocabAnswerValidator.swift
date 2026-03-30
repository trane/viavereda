import Foundation

// MARK: - VocabAnswerValidator Protocol

/// Validates user answers for vocabulary cards in both PT→EN and EN→PT directions.
///
/// Validation rules:
/// - Case insensitive (House == house)
/// - Whitespace normalized (trim + collapse)
/// - Accents required (capa ≠ capá) - uses canonical Unicode normalization
/// - PT format must include article (a casa, o carro) when noun
public protocol VocabAnswerValidator: Sendable {
    /// Validates an answer for PT→EN direction (Portuguese shown, English expected).
    /// - Parameters:
    ///   - card: The vocabulary card being answered
    ///   - answer: The user's answer in English
    /// - Returns: true if the answer matches any of the card's English meanings
    func validatePtToEnAnswer(card: VocabCard, answer: String) -> Bool

    /// Validates an answer for EN→PT direction (English shown, Portuguese expected).
    /// - Parameters:
    ///   - card: The vocabulary card being answered
    ///   - answer: The user's answer in Portuguese (should include article for nouns)
    /// - Returns: true if the answer matches the Portuguese word with correct article
    func validateEnToPtAnswer(card: VocabCard, answer: String) -> Bool

    /// Normalizes an answer string for comparison.
    /// - Lowercases the string
    /// - Trims leading/trailing whitespace
    /// - Collapses multiple whitespace characters to single space
    /// - Preserves accents (uses NFC normalization for consistent comparison)
    /// - Parameter answer: The answer to normalize
    /// - Returns: Normalized answer string
    func normalizeAnswer(_ answer: String) -> String

    /// Checks if a user answer matches any synonym in a translation string.
    /// Synonyms are separated by " / " (e.g., "free-throw lane / paint").
    /// - Parameters:
    ///   - answer: The user's answer
    ///   - translation: The translation string potentially containing synonyms
    /// - Returns: true if the answer matches any synonym
    func matchesAnySynonym(answer: String, translation: String) -> Bool
}

// MARK: - DefaultVocabAnswerValidator

/// Default implementation of VocabAnswerValidator.
public struct DefaultVocabAnswerValidator: VocabAnswerValidator {

    public init() {}

    // MARK: - PT→EN Validation

    public func validatePtToEnAnswer(card: VocabCard, answer: String) -> Bool {
        // Empty answers are always incorrect
        guard !normalizeAnswer(answer).isEmpty else {
            return false
        }

        // Check against all English meanings (each meaning may have synonyms)
        return card.meanings.contains { meaning in
            matchesAnySynonym(answer: answer, translation: meaning.english)
        }
    }

    // MARK: - EN→PT Validation

    public func validateEnToPtAnswer(card: VocabCard, answer: String) -> Bool {
        let normalizedAnswer = normalizeAnswer(answer)

        // Empty answers are always incorrect
        guard !normalizedAnswer.isEmpty else {
            return false
        }

        // Expected format is "article baseWord" (e.g., "a casa", "o carro")
        let expectedAnswer = normalizeAnswer(card.portuguese)

        return normalizedAnswer == expectedAnswer
    }

    // MARK: - Normalization

    public func normalizeAnswer(_ answer: String) -> String {
        // Apply NFC normalization for consistent Unicode comparison
        // This ensures accented characters are compared correctly
        let normalized = answer.precomposedStringWithCanonicalMapping

        // Split on whitespace, filter empty components, join with single space
        // This handles: leading/trailing whitespace, multiple spaces, tabs, non-breaking spaces
        return normalized
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
            .lowercased()
    }

    // MARK: - Synonym Matching

    public func matchesAnySynonym(answer: String, translation: String) -> Bool {
        let normalizedAnswer = normalizeAnswer(answer)

        // Empty answers never match
        guard !normalizedAnswer.isEmpty else {
            return false
        }

        // Generate all acceptable answers from the translation
        let acceptableAnswers = generateAcceptableAnswers(from: translation)

        // Check if the normalized answer matches any acceptable answer
        let normalizedForComparison = normalizeForSynonymComparison(normalizedAnswer)

        return acceptableAnswers.contains { acceptable in
            if acceptable == normalizedForComparison {
                return true
            }
            // For infinitive verbs: if acceptable starts with "to ", also accept without "to "
            // e.g., "to blackmail" should accept "blackmail"
            if acceptable.hasPrefix("to ") {
                let withoutTo = String(acceptable.dropFirst(3))
                if withoutTo == normalizedForComparison {
                    return true
                }
            }
            return false
        }
    }

    /// Generates all acceptable answers from a translation string.
    /// Handles both spaced synonyms (e.g., "house / home") and
    /// slash-separated alternatives (e.g., "to change/transition").
    ///
    /// For "to change/transition", generates:
    /// - "to change/transition" (original)
    /// - "to change" (prefix + first alternative)
    /// - "to transition" (prefix + second alternative)
    /// - "change" (first alternative alone)
    /// - "transition" (second alternative alone)
    ///
    /// Also strips parenthetical context from translations:
    /// - "to go (well/badly)" accepts "to go"
    /// - "reins (for controlling a horse)" accepts "reins"
    private func generateAcceptableAnswers(from translation: String) -> [String] {
        // First split on " / " to get top-level synonyms
        let topLevelSynonyms = translation.components(separatedBy: " / ")

        var acceptableAnswers: [String] = []

        for synonym in topLevelSynonyms {
            // Add the synonym itself (normalized)
            acceptableAnswers.append(normalizeForSynonymComparison(synonym))

            // Also add the synonym with parenthetical content stripped
            // e.g., "to go (well/badly)" -> "to go"
            let withoutParenthetical = stripParentheticalContent(synonym)
            if withoutParenthetical != synonym {
                acceptableAnswers.append(normalizeForSynonymComparison(withoutParenthetical))
            }

            // Check if this synonym contains slash-separated alternatives (no spaces around slash)
            // e.g., "to change/transition" or "change/transition"
            let slashAlternatives = expandSlashAlternatives(synonym)
            acceptableAnswers.append(contentsOf: slashAlternatives.map { normalizeForSynonymComparison($0) })
        }

        return acceptableAnswers
    }

    /// Strips parenthetical content from a translation string.
    /// - "to go (well/badly)" -> "to go"
    /// - "reins (for controlling a horse)" -> "reins"
    private func stripParentheticalContent(_ text: String) -> String {
        guard let parenIndex = text.firstIndex(of: "(") else {
            return text
        }
        return String(text[..<parenIndex]).trimmingCharacters(in: .whitespaces)
    }

    /// Expands slash-separated alternatives within a phrase.
    /// For "to change/transition", returns ["to change", "to transition", "change", "transition"]
    /// For "a/b/c", returns ["a", "b", "c"]
    private func expandSlashAlternatives(_ text: String) -> [String] {
        // Find words containing "/" that aren't surrounded by spaces (those are handled by " / " split)
        // Use regex-like approach: split the text into words and find the one with "/"
        let words = text.components(separatedBy: .whitespaces).filter { !$0.isEmpty }

        // Find if any word contains a "/" (indicating alternatives)
        guard let slashWordIndex = words.firstIndex(where: { $0.contains("/") && !$0.hasPrefix("/") && !$0.hasSuffix("/") }) else {
            return []
        }

        let slashWord = words[slashWordIndex]
        let alternatives = slashWord.components(separatedBy: "/").filter { !$0.isEmpty }

        // If no valid alternatives found, return empty
        guard alternatives.count > 1 else {
            return []
        }

        // Get prefix (words before the slash word) and suffix (words after)
        let prefix = words[0..<slashWordIndex].joined(separator: " ")
        let suffix = words[(slashWordIndex + 1)...].joined(separator: " ")

        var results: [String] = []

        for alt in alternatives {
            // Build the full phrase with this alternative
            var parts: [String] = []
            if !prefix.isEmpty { parts.append(prefix) }
            parts.append(alt)
            if !suffix.isEmpty { parts.append(suffix) }

            let withPrefix = parts.joined(separator: " ")
            results.append(withPrefix)

            // Also add the alternative alone (without prefix/suffix) if there's a prefix
            if !prefix.isEmpty {
                results.append(alt)
            }
        }

        return results
    }

    /// Normalizes a string for synonym comparison.
    /// In addition to standard normalization, this also normalizes hyphens to spaces
    /// so "free-throw lane" matches "free throw lane".
    private func normalizeForSynonymComparison(_ text: String) -> String {
        // First apply standard normalization
        let normalized = normalizeAnswer(text)

        // Replace hyphens with spaces and re-normalize to collapse any double spaces
        let withoutHyphens = normalized.replacingOccurrences(of: "-", with: " ")

        // Re-apply whitespace normalization to collapse any double spaces
        return withoutHyphens
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }
}
