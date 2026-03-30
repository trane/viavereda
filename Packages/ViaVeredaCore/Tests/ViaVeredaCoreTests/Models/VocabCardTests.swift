import XCTest
@testable import ViaVeredaCore

/// Tests for VocabCard and VocabMeaning functionality
final class VocabCardTests: XCTestCase {

    // MARK: - VocabMeaning Tests

    func testDisplayEnglishStripsParentheticalContent() {
        let meaning = VocabMeaning(
            english: "reins (for controlling a horse)",
            cefrLevel: .a2,
            context: "horseriding",
            examples: []
        )

        XCTAssertEqual(meaning.displayEnglish, "reins")
    }

    func testDisplayEnglishReturnsFullTextWithoutParentheses() {
        let meaning = VocabMeaning(
            english: "house",
            cefrLevel: .a1,
            context: nil,
            examples: []
        )

        XCTAssertEqual(meaning.displayEnglish, "house")
    }

    func testNormalizedTranslationIsLowercased() {
        let meaning = VocabMeaning(
            english: "To Anchor",
            cefrLevel: .a1,
            context: nil,
            examples: []
        )

        XCTAssertEqual(meaning.normalizedTranslation, "to anchor")
    }

    func testNormalizedTranslationStripsParenthesesAndTrims() {
        let meaning = VocabMeaning(
            english: "  Reins (for controlling a horse)  ",
            cefrLevel: .a2,
            context: nil,
            examples: []
        )

        XCTAssertEqual(meaning.normalizedTranslation, "reins")
    }

    // MARK: - Deduplication Tests

    func testDeduplicateMergesSameTranslation() {
        // Given: Multiple meanings with the same translation
        let meanings = [
            VocabMeaning(
                english: "to anchor",
                cefrLevel: .a1,
                context: "fazer fundear",
                examples: ["Example 1"]
            ),
            VocabMeaning(
                english: "to anchor",
                cefrLevel: .a2,
                context: nil, // Will become "general"
                examples: ["Example 2"]
            )
        ]

        // When: Deduplicating
        let merged = meanings.deduplicatedByTranslation()

        // Then: Should produce one merged meaning
        XCTAssertEqual(merged.count, 1)
        XCTAssertEqual(merged[0].combinedContext, "fazer fundear / general")
        XCTAssertEqual(merged[0].translation, "to anchor")
        XCTAssertEqual(merged[0].examples.count, 2)
        XCTAssertEqual(merged[0].cefrLevel, .a2) // Higher of .a1 and .a2
        XCTAssertEqual(merged[0].originalMeanings.count, 2)
    }

    func testDeduplicatePreservesDifferentTranslations() {
        // Given: Meanings with different translations
        let meanings = [
            VocabMeaning(
                english: "to anchor",
                cefrLevel: .a1,
                context: "fazer fundear",
                examples: ["Example 1"]
            ),
            VocabMeaning(
                english: "to base",
                cefrLevel: .b1,
                context: "procurar apoio",
                examples: ["Example 2"]
            )
        ]

        // When: Deduplicating
        let merged = meanings.deduplicatedByTranslation()

        // Then: Should produce two separate meanings
        XCTAssertEqual(merged.count, 2)

        // Should be sorted by CEFR level (A1 before B1)
        XCTAssertEqual(merged[0].translation, "to anchor")
        XCTAssertEqual(merged[0].cefrLevel, .a1)
        XCTAssertEqual(merged[1].translation, "to base")
        XCTAssertEqual(merged[1].cefrLevel, .b1)
    }

    func testDeduplicateCaseInsensitive() {
        // Given: Meanings with same translation but different casing
        let meanings = [
            VocabMeaning(
                english: "To Anchor",
                cefrLevel: .a1,
                context: "context1",
                examples: []
            ),
            VocabMeaning(
                english: "to anchor",
                cefrLevel: .a2,
                context: "context2",
                examples: []
            )
        ]

        // When: Deduplicating
        let merged = meanings.deduplicatedByTranslation()

        // Then: Should merge them (case-insensitive match)
        XCTAssertEqual(merged.count, 1)
        XCTAssertEqual(merged[0].combinedContext, "context1 / context2")
    }

    func testDeduplicateIgnoresParentheticalContent() {
        // Given: Meanings with same base translation but different parenthetical content
        let meanings = [
            VocabMeaning(
                english: "reins (for controlling a horse)",
                cefrLevel: .a1,
                context: "horseriding",
                examples: []
            ),
            VocabMeaning(
                english: "reins (management)",
                cefrLevel: .b1,
                context: "management",
                examples: []
            )
        ]

        // When: Deduplicating
        let merged = meanings.deduplicatedByTranslation()

        // Then: Should merge them (same base translation "reins")
        XCTAssertEqual(merged.count, 1)
        XCTAssertEqual(merged[0].combinedContext, "horseriding / management")
        XCTAssertEqual(merged[0].cefrLevel, .b1) // Higher level
    }

    func testDeduplicateSortsByCefrLevel() {
        // Given: Meanings at different CEFR levels
        let meanings = [
            VocabMeaning(english: "advanced", cefrLevel: .c1, context: "c1", examples: []),
            VocabMeaning(english: "beginner", cefrLevel: .a1, context: "a1", examples: []),
            VocabMeaning(english: "intermediate", cefrLevel: .b2, context: "b2", examples: [])
        ]

        // When: Deduplicating
        let merged = meanings.deduplicatedByTranslation()

        // Then: Should be sorted by CEFR level (easiest first)
        XCTAssertEqual(merged[0].cefrLevel, .a1)
        XCTAssertEqual(merged[1].cefrLevel, .b2)
        XCTAssertEqual(merged[2].cefrLevel, .c1)
    }

    func testDeduplicateEmptyArray() {
        // Given: Empty array
        let meanings: [VocabMeaning] = []

        // When: Deduplicating
        let merged = meanings.deduplicatedByTranslation()

        // Then: Should return empty array
        XCTAssertEqual(merged.count, 0)
    }

    func testDeduplicateSingleMeaning() {
        // Given: Single meaning
        let meanings = [
            VocabMeaning(
                english: "house",
                cefrLevel: .a1,
                context: "general",
                examples: ["A casa e grande"]
            )
        ]

        // When: Deduplicating
        let merged = meanings.deduplicatedByTranslation()

        // Then: Should return one merged meaning
        XCTAssertEqual(merged.count, 1)
        XCTAssertEqual(merged[0].combinedContext, "general")
        XCTAssertEqual(merged[0].translation, "house")
    }

    func testDeduplicatePreservesAllExamples() {
        // Given: Multiple meanings with multiple examples each
        let meanings = [
            VocabMeaning(
                english: "to see",
                cefrLevel: .a1,
                context: "vision",
                examples: ["Example 1", "Example 2"]
            ),
            VocabMeaning(
                english: "to see",
                cefrLevel: .a2,
                context: "understanding",
                examples: ["Example 3"]
            )
        ]

        // When: Deduplicating
        let merged = meanings.deduplicatedByTranslation()

        // Then: Should preserve all examples
        XCTAssertEqual(merged.count, 1)
        XCTAssertEqual(merged[0].examples.count, 3)
        XCTAssertTrue(merged[0].examples.contains("Example 1"))
        XCTAssertTrue(merged[0].examples.contains("Example 2"))
        XCTAssertTrue(merged[0].examples.contains("Example 3"))
    }

    func testDeduplicateThreeMeaningsSameTranslation() {
        // Given: Three meanings with the same translation (like ancorar's case)
        let meanings = [
            VocabMeaning(
                english: "to anchor",
                cefrLevel: .a1,
                context: "fazer fundear",
                examples: ["O pescador ancorou o barco no porto."]
            ),
            VocabMeaning(
                english: "to anchor",
                cefrLevel: .a2,
                context: nil,
                examples: ["O navio ancorou perto da ilha."]
            ),
            VocabMeaning(
                english: "to base",
                cefrLevel: .b1,
                context: "procurar apoio",
                examples: ["A nova politica esta ancorada nos direitos humanos."]
            )
        ]

        // When: Deduplicating
        let merged = meanings.deduplicatedByTranslation()

        // Then: Should produce two meanings (anchor merged, base separate)
        XCTAssertEqual(merged.count, 2)

        // Find the "to anchor" merged meaning
        let anchorMeaning = merged.first { $0.translation == "to anchor" }
        XCTAssertNotNil(anchorMeaning)
        XCTAssertEqual(anchorMeaning?.combinedContext, "fazer fundear / general")
        XCTAssertEqual(anchorMeaning?.cefrLevel, .a2) // Higher of .a1 and .a2
        XCTAssertEqual(anchorMeaning?.originalMeanings.count, 2)

        // Find the "to base" meaning
        let baseMeaning = merged.first { $0.translation == "to base" }
        XCTAssertNotNil(baseMeaning)
        XCTAssertEqual(baseMeaning?.combinedContext, "procurar apoio")
        XCTAssertEqual(baseMeaning?.cefrLevel, .b1)
    }

    // MARK: - VocabCard Tests

    func testPortugueseWithFeminineGender() {
        let card = VocabCard(
            id: "test-casa-f",
            baseWord: "casa",
            gender: .feminine,
            cefrLevel: .a1,
            meanings: []
        )

        XCTAssertEqual(card.portuguese, "a casa")
    }

    func testPortugueseWithMasculineGender() {
        let card = VocabCard(
            id: "test-carro-m",
            baseWord: "carro",
            gender: .masculine,
            cefrLevel: .a1,
            meanings: []
        )

        XCTAssertEqual(card.portuguese, "o carro")
    }

    func testPortugueseWithUnknownGenderReturnsBaseWord() {
        let card = VocabCard(
            id: "test-ancorar-v",
            baseWord: "ancorar",
            gender: .unknown,
            cefrLevel: .a1,
            meanings: []
        )

        XCTAssertEqual(card.portuguese, "ancorar")
    }

    func testCardType() {
        let card = VocabCard(
            id: "test",
            baseWord: "test",
            gender: .unknown,
            cefrLevel: .a1,
            meanings: []
        )

        XCTAssertEqual(card.cardType, .vocabulary)
    }

    // MARK: - EN→PT Context Generation Tests
    //
    // These tests verify the data model behavior that supports the EN→PT direction
    // in VocabPracticeSessionViewModel.createContextMeanings.
    //
    // For EN→PT direction:
    // - All meanings translate to the SAME Portuguese word
    // - So we create ONE context with combined English meanings as the prompt
    // - Example: "casa" has meanings ["house", "home"] → prompt: "house / home"

    /// Verifies that displayEnglish values can be combined for EN→PT prompts
    func testMeaningsCanBeCombinedForEnToPtPrompt() {
        // Given: A card with multiple meanings (typical for multi-meaning Portuguese words)
        let meanings = [
            VocabMeaning(english: "house", cefrLevel: .a1, context: "building", examples: []),
            VocabMeaning(english: "home", cefrLevel: .a1, context: "place", examples: []),
            VocabMeaning(english: "household", cefrLevel: .b1, context: "family", examples: [])
        ]

        // When: We combine displayEnglish values (as createContextMeanings does for EN→PT)
        let combinedEnglish = meanings.map(\.displayEnglish).joined(separator: " / ")

        // Then: The combined string should include all meanings
        XCTAssertEqual(combinedEnglish, "house / home / household")
    }

    /// Verifies that displayEnglish strips parenthetical content when combining
    func testCombinedMeaningsStripParentheticalContent() {
        // Given: Meanings with parenthetical context that should be stripped
        let meanings = [
            VocabMeaning(english: "reins (for controlling a horse)", cefrLevel: .a2, context: nil, examples: []),
            VocabMeaning(english: "reins (management)", cefrLevel: .b1, context: nil, examples: [])
        ]

        // When: We combine displayEnglish values
        let combinedEnglish = meanings.map(\.displayEnglish).joined(separator: " / ")

        // Then: Should strip parenthetical content (both become "reins")
        XCTAssertEqual(combinedEnglish, "reins / reins")
        // Note: In practice, these would be deduplicated for PT→EN, but for EN→PT
        // the ViewModel would typically show the unique combined text
    }

    /// Verifies contexts can be combined (for the context tag in EN→PT)
    func testContextsCanBeCombinedForEnToPtTag() {
        // Given: Meanings with various contexts
        let meanings = [
            VocabMeaning(english: "court", cefrLevel: .a2, context: "sports", examples: []),
            VocabMeaning(english: "block", cefrLevel: .b1, context: "geography", examples: []),
            VocabMeaning(english: "season", cefrLevel: .b2, context: nil, examples: []) // nil → "general"
        ]

        // When: We combine contexts (as createContextMeanings does for EN→PT)
        let combinedContexts = meanings.compactMap(\.context).joined(separator: " / ")

        // Then: Should include all non-nil contexts
        XCTAssertEqual(combinedContexts, "sports / geography")
    }

    /// Verifies that single-meaning cards work correctly for EN→PT
    func testSingleMeaningCardForEnToPt() {
        // Given: A card with a single meaning
        let meanings = [
            VocabMeaning(english: "car", cefrLevel: .a1, context: "vehicle", examples: [])
        ]

        // When: We combine (single item)
        let combinedEnglish = meanings.map(\.displayEnglish).joined(separator: " / ")
        let combinedContexts = meanings.compactMap(\.context).joined(separator: " / ")

        // Then: Should work correctly for single items
        XCTAssertEqual(combinedEnglish, "car")
        XCTAssertEqual(combinedContexts, "vehicle")
    }
}
