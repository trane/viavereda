import Testing
import Foundation
@testable import ViaVeredaCore

@Suite("VocabAnswerValidator Tests")
struct VocabAnswerValidatorTests {

    // MARK: - Test Data Helpers

    func makeTestCard(
        baseWord: String = "casa",
        gender: Gender = .feminine,
        meanings: [String] = ["house", "home"]
    ) -> VocabCard {
        VocabCard(
            id: "test-\(baseWord)",
            baseWord: baseWord,
            gender: gender,
            cefrLevel: .a1,
            meanings: meanings.map { VocabMeaning(english: $0, cefrLevel: .a1) }
        )
    }

    // MARK: - PT→EN Validation Tests

    @Test("validatePtToEnAnswer accepts exact match")
    func ptToEnAcceptsExactMatch() {
        let validator = DefaultVocabAnswerValidator()
        let card = makeTestCard(meanings: ["house", "home"])

        #expect(validator.validatePtToEnAnswer(card: card, answer: "house") == true)
        #expect(validator.validatePtToEnAnswer(card: card, answer: "home") == true)
    }

    @Test("validatePtToEnAnswer is case insensitive")
    func ptToEnIsCaseInsensitive() {
        let validator = DefaultVocabAnswerValidator()
        let card = makeTestCard(meanings: ["house"])

        #expect(validator.validatePtToEnAnswer(card: card, answer: "House") == true)
        #expect(validator.validatePtToEnAnswer(card: card, answer: "HOUSE") == true)
        #expect(validator.validatePtToEnAnswer(card: card, answer: "hOuSe") == true)
    }

    @Test("validatePtToEnAnswer trims whitespace")
    func ptToEnTrimsWhitespace() {
        let validator = DefaultVocabAnswerValidator()
        let card = makeTestCard(meanings: ["house"])

        #expect(validator.validatePtToEnAnswer(card: card, answer: "  house  ") == true)
        #expect(validator.validatePtToEnAnswer(card: card, answer: " house") == true)
        #expect(validator.validatePtToEnAnswer(card: card, answer: "house ") == true)
    }

    @Test("validatePtToEnAnswer normalizes whitespace")
    func ptToEnNormalizesWhitespace() {
        let validator = DefaultVocabAnswerValidator()
        let card = makeTestCard(meanings: ["living room"])

        // Multiple spaces
        #expect(validator.validatePtToEnAnswer(card: card, answer: "living   room") == true)

        // Non-breaking space
        #expect(validator.validatePtToEnAnswer(card: card, answer: "living\u{00A0}room") == true)

        // Tab
        #expect(validator.validatePtToEnAnswer(card: card, answer: "living\troom") == true)

        // Mixed
        #expect(validator.validatePtToEnAnswer(card: card, answer: "  living \u{00A0}\t room  ") == true)
    }

    @Test("validatePtToEnAnswer rejects incorrect answers")
    func ptToEnRejectsIncorrect() {
        let validator = DefaultVocabAnswerValidator()
        let card = makeTestCard(meanings: ["house", "home"])

        #expect(validator.validatePtToEnAnswer(card: card, answer: "car") == false)
        #expect(validator.validatePtToEnAnswer(card: card, answer: "hous") == false)
        #expect(validator.validatePtToEnAnswer(card: card, answer: "houses") == false)
    }

    @Test("validatePtToEnAnswer rejects empty answers")
    func ptToEnRejectsEmpty() {
        let validator = DefaultVocabAnswerValidator()
        let card = makeTestCard(meanings: ["house"])

        #expect(validator.validatePtToEnAnswer(card: card, answer: "") == false)
        #expect(validator.validatePtToEnAnswer(card: card, answer: "   ") == false)
        #expect(validator.validatePtToEnAnswer(card: card, answer: "\t\n") == false)
    }

    @Test("validatePtToEnAnswer accepts any valid meaning")
    func ptToEnAcceptsAnyMeaning() {
        let validator = DefaultVocabAnswerValidator()
        let card = makeTestCard(meanings: ["house", "home", "household"])

        #expect(validator.validatePtToEnAnswer(card: card, answer: "house") == true)
        #expect(validator.validatePtToEnAnswer(card: card, answer: "home") == true)
        #expect(validator.validatePtToEnAnswer(card: card, answer: "household") == true)
    }

    // MARK: - EN→PT Validation Tests

    @Test("validateEnToPtAnswer accepts exact match with article")
    func enToPtAcceptsExactMatchWithArticle() {
        let validator = DefaultVocabAnswerValidator()
        let feminineCard = makeTestCard(baseWord: "casa", gender: .feminine)
        let masculineCard = makeTestCard(baseWord: "carro", gender: .masculine)

        #expect(validator.validateEnToPtAnswer(card: feminineCard, answer: "a casa") == true)
        #expect(validator.validateEnToPtAnswer(card: masculineCard, answer: "o carro") == true)
    }

    @Test("validateEnToPtAnswer is case insensitive")
    func enToPtIsCaseInsensitive() {
        let validator = DefaultVocabAnswerValidator()
        let card = makeTestCard(baseWord: "casa", gender: .feminine)

        #expect(validator.validateEnToPtAnswer(card: card, answer: "A Casa") == true)
        #expect(validator.validateEnToPtAnswer(card: card, answer: "A CASA") == true)
        #expect(validator.validateEnToPtAnswer(card: card, answer: "a CASA") == true)
    }

    @Test("validateEnToPtAnswer trims whitespace")
    func enToPtTrimsWhitespace() {
        let validator = DefaultVocabAnswerValidator()
        let card = makeTestCard(baseWord: "casa", gender: .feminine)

        #expect(validator.validateEnToPtAnswer(card: card, answer: "  a casa  ") == true)
        #expect(validator.validateEnToPtAnswer(card: card, answer: " a casa") == true)
        #expect(validator.validateEnToPtAnswer(card: card, answer: "a casa ") == true)
    }

    @Test("validateEnToPtAnswer normalizes whitespace")
    func enToPtNormalizesWhitespace() {
        let validator = DefaultVocabAnswerValidator()
        let card = makeTestCard(baseWord: "casa", gender: .feminine)

        // Multiple spaces
        #expect(validator.validateEnToPtAnswer(card: card, answer: "a   casa") == true)

        // Non-breaking space
        #expect(validator.validateEnToPtAnswer(card: card, answer: "a\u{00A0}casa") == true)

        // Tab
        #expect(validator.validateEnToPtAnswer(card: card, answer: "a\tcasa") == true)
    }

    @Test("validateEnToPtAnswer requires article")
    func enToPtRequiresArticle() {
        let validator = DefaultVocabAnswerValidator()
        let card = makeTestCard(baseWord: "casa", gender: .feminine)

        // Without article should fail
        #expect(validator.validateEnToPtAnswer(card: card, answer: "casa") == false)
    }

    @Test("validateEnToPtAnswer requires correct article for gender")
    func enToPtRequiresCorrectArticle() {
        let validator = DefaultVocabAnswerValidator()
        let feminineCard = makeTestCard(baseWord: "casa", gender: .feminine)
        let masculineCard = makeTestCard(baseWord: "carro", gender: .masculine)

        // Wrong article for feminine noun
        #expect(validator.validateEnToPtAnswer(card: feminineCard, answer: "o casa") == false)

        // Wrong article for masculine noun
        #expect(validator.validateEnToPtAnswer(card: masculineCard, answer: "a carro") == false)
    }

    @Test("validateEnToPtAnswer rejects empty answers")
    func enToPtRejectsEmpty() {
        let validator = DefaultVocabAnswerValidator()
        let card = makeTestCard()

        #expect(validator.validateEnToPtAnswer(card: card, answer: "") == false)
        #expect(validator.validateEnToPtAnswer(card: card, answer: "   ") == false)
        #expect(validator.validateEnToPtAnswer(card: card, answer: "\t\n") == false)
    }

    @Test("validateEnToPtAnswer rejects incorrect word")
    func enToPtRejectsIncorrectWord() {
        let validator = DefaultVocabAnswerValidator()
        let card = makeTestCard(baseWord: "casa", gender: .feminine)

        #expect(validator.validateEnToPtAnswer(card: card, answer: "a carro") == false)
        #expect(validator.validateEnToPtAnswer(card: card, answer: "a cas") == false)
        #expect(validator.validateEnToPtAnswer(card: card, answer: "a casas") == false)
    }

    // MARK: - Accent Validation Tests

    @Test("validatePtToEnAnswer requires accents")
    func ptToEnRequiresAccents() {
        let validator = DefaultVocabAnswerValidator()
        // English word with accent (rare but possible in loanwords)
        let card = makeTestCard(meanings: ["café"])

        #expect(validator.validatePtToEnAnswer(card: card, answer: "café") == true)
        #expect(validator.validatePtToEnAnswer(card: card, answer: "cafe") == false)
    }

    @Test("validateEnToPtAnswer requires accents on Portuguese words")
    func enToPtRequiresAccents() {
        let validator = DefaultVocabAnswerValidator()
        let card = makeTestCard(baseWord: "coração", gender: .masculine)

        // Correct with accent
        #expect(validator.validateEnToPtAnswer(card: card, answer: "o coração") == true)

        // Missing accent should fail
        #expect(validator.validateEnToPtAnswer(card: card, answer: "o coracao") == false)
    }

    @Test("validateEnToPtAnswer is accent-sensitive - cedilla")
    func enToPtAccentSensitiveCedilla() {
        let validator = DefaultVocabAnswerValidator()
        let card = makeTestCard(baseWord: "cabeça", gender: .feminine)

        // Correct with cedilla
        #expect(validator.validateEnToPtAnswer(card: card, answer: "a cabeça") == true)

        // Missing cedilla should fail
        #expect(validator.validateEnToPtAnswer(card: card, answer: "a cabeca") == false)
    }

    @Test("validateEnToPtAnswer is accent-sensitive - acute")
    func enToPtAccentSensitiveAcute() {
        let validator = DefaultVocabAnswerValidator()
        let card = makeTestCard(baseWord: "café", gender: .masculine)

        // Correct with acute accent
        #expect(validator.validateEnToPtAnswer(card: card, answer: "o café") == true)

        // Missing acute accent should fail
        #expect(validator.validateEnToPtAnswer(card: card, answer: "o cafe") == false)
    }

    @Test("validateEnToPtAnswer is accent-sensitive - circumflex")
    func enToPtAccentSensitiveCircumflex() {
        let validator = DefaultVocabAnswerValidator()
        let card = makeTestCard(baseWord: "você", gender: .masculine)

        // Correct with circumflex
        #expect(validator.validateEnToPtAnswer(card: card, answer: "o você") == true)

        // Missing circumflex should fail
        #expect(validator.validateEnToPtAnswer(card: card, answer: "o voce") == false)
    }

    @Test("validateEnToPtAnswer is accent-sensitive - tilde")
    func enToPtAccentSensitiveTilde() {
        let validator = DefaultVocabAnswerValidator()
        let card = makeTestCard(baseWord: "mão", gender: .feminine)

        // Correct with tilde
        #expect(validator.validateEnToPtAnswer(card: card, answer: "a mão") == true)

        // Missing tilde should fail
        #expect(validator.validateEnToPtAnswer(card: card, answer: "a mao") == false)
    }

    @Test("validateEnToPtAnswer handles decomposed vs precomposed Unicode")
    func enToPtHandlesUnicodeNormalization() {
        let validator = DefaultVocabAnswerValidator()
        let card = makeTestCard(baseWord: "café", gender: .masculine)

        // Precomposed form (NFC): é is U+00E9
        let precomposed = "o café"
        #expect(validator.validateEnToPtAnswer(card: card, answer: precomposed) == true)

        // Decomposed form (NFD): e + combining acute accent (U+0065 U+0301)
        let decomposed = "o cafe\u{0301}"
        #expect(validator.validateEnToPtAnswer(card: card, answer: decomposed) == true)
    }

    // MARK: - normalizeAnswer Tests

    @Test("normalizeAnswer lowercases")
    func normalizeAnswerLowercases() {
        let validator = DefaultVocabAnswerValidator()

        #expect(validator.normalizeAnswer("HELLO") == "hello")
        #expect(validator.normalizeAnswer("Hello World") == "hello world")
        #expect(validator.normalizeAnswer("HeLLo") == "hello")
    }

    @Test("normalizeAnswer trims whitespace")
    func normalizeAnswerTrims() {
        let validator = DefaultVocabAnswerValidator()

        #expect(validator.normalizeAnswer("  hello  ") == "hello")
        #expect(validator.normalizeAnswer("\thello\n") == "hello")
        #expect(validator.normalizeAnswer(" \t hello \n ") == "hello")
    }

    @Test("normalizeAnswer collapses whitespace")
    func normalizeAnswerCollapsesWhitespace() {
        let validator = DefaultVocabAnswerValidator()

        #expect(validator.normalizeAnswer("hello   world") == "hello world")
        #expect(validator.normalizeAnswer("hello\t\tworld") == "hello world")
        #expect(validator.normalizeAnswer("hello  \t  world") == "hello world")
    }

    @Test("normalizeAnswer handles non-breaking space")
    func normalizeAnswerHandlesNbsp() {
        let validator = DefaultVocabAnswerValidator()

        #expect(validator.normalizeAnswer("hello\u{00A0}world") == "hello world")
        #expect(validator.normalizeAnswer("hello\u{00A0}\u{00A0}world") == "hello world")
    }

    @Test("normalizeAnswer preserves accents")
    func normalizeAnswerPreservesAccents() {
        let validator = DefaultVocabAnswerValidator()

        #expect(validator.normalizeAnswer("café") == "café")
        #expect(validator.normalizeAnswer("coração") == "coração")
        #expect(validator.normalizeAnswer("cabeça") == "cabeça")
        #expect(validator.normalizeAnswer("você") == "você")
        #expect(validator.normalizeAnswer("mão") == "mão")
    }

    @Test("normalizeAnswer handles empty and whitespace-only strings")
    func normalizeAnswerHandlesEmptyStrings() {
        let validator = DefaultVocabAnswerValidator()

        #expect(validator.normalizeAnswer("") == "")
        #expect(validator.normalizeAnswer("   ") == "")
        #expect(validator.normalizeAnswer("\t\n") == "")
    }

    // MARK: - Edge Cases

    @Test("handles single-meaning card")
    func handlesSingleMeaningCard() {
        let validator = DefaultVocabAnswerValidator()
        let card = makeTestCard(meanings: ["house"])

        #expect(validator.validatePtToEnAnswer(card: card, answer: "house") == true)
        #expect(validator.validatePtToEnAnswer(card: card, answer: "home") == false)
    }

    @Test("handles multi-word meanings")
    func handlesMultiWordMeanings() {
        let validator = DefaultVocabAnswerValidator()
        let card = makeTestCard(baseWord: "sala de estar", meanings: ["living room"])

        #expect(validator.validatePtToEnAnswer(card: card, answer: "living room") == true)
        #expect(validator.validatePtToEnAnswer(card: card, answer: "living  room") == true)
        #expect(validator.validateEnToPtAnswer(card: card, answer: "a sala de estar") == true)
    }

    @Test("handles special characters in meanings")
    func handlesSpecialCharacters() {
        let validator = DefaultVocabAnswerValidator()
        let card = makeTestCard(meanings: ["mother-in-law"])

        #expect(validator.validatePtToEnAnswer(card: card, answer: "mother-in-law") == true)
    }

    // MARK: - Synonym Matching Tests

    @Test("matchesAnySynonym accepts any synonym separated by ' / '")
    func matchesAnySynonymAcceptsAnySynonym() {
        let validator = DefaultVocabAnswerValidator()

        // Basic synonym matching
        #expect(validator.matchesAnySynonym(answer: "paint", translation: "free-throw lane / paint") == true)
        #expect(validator.matchesAnySynonym(answer: "free-throw lane", translation: "free-throw lane / paint") == true)

        // Should not match partial synonyms
        #expect(validator.matchesAnySynonym(answer: "free", translation: "free-throw lane / paint") == false)
        #expect(validator.matchesAnySynonym(answer: "lane", translation: "free-throw lane / paint") == false)
    }

    @Test("matchesAnySynonym normalizes hyphens to spaces")
    func matchesAnySynonymNormalizesHyphens() {
        let validator = DefaultVocabAnswerValidator()

        // User types without hyphen, translation has hyphen
        #expect(validator.matchesAnySynonym(answer: "free throw lane", translation: "free-throw lane / paint") == true)

        // User types with hyphen, translation has hyphen
        #expect(validator.matchesAnySynonym(answer: "free-throw lane", translation: "free-throw lane / paint") == true)

        // Multiple hyphens
        #expect(validator.matchesAnySynonym(answer: "mother in law", translation: "mother-in-law") == true)
        #expect(validator.matchesAnySynonym(answer: "mother-in-law", translation: "mother-in-law") == true)
    }

    @Test("matchesAnySynonym is case insensitive")
    func matchesAnySynonymCaseInsensitive() {
        let validator = DefaultVocabAnswerValidator()

        #expect(validator.matchesAnySynonym(answer: "PAINT", translation: "free-throw lane / paint") == true)
        #expect(validator.matchesAnySynonym(answer: "Paint", translation: "free-throw lane / paint") == true)
        #expect(validator.matchesAnySynonym(answer: "FREE-THROW LANE", translation: "free-throw lane / paint") == true)
    }

    @Test("matchesAnySynonym trims whitespace")
    func matchesAnySynonymTrimsWhitespace() {
        let validator = DefaultVocabAnswerValidator()

        #expect(validator.matchesAnySynonym(answer: "  paint  ", translation: "free-throw lane / paint") == true)
        #expect(validator.matchesAnySynonym(answer: "\tpaint\n", translation: "free-throw lane / paint") == true)
    }

    @Test("matchesAnySynonym rejects empty answers")
    func matchesAnySynonymRejectsEmpty() {
        let validator = DefaultVocabAnswerValidator()

        #expect(validator.matchesAnySynonym(answer: "", translation: "free-throw lane / paint") == false)
        #expect(validator.matchesAnySynonym(answer: "   ", translation: "free-throw lane / paint") == false)
    }

    @Test("matchesAnySynonym rejects incorrect answers")
    func matchesAnySynonymRejectsIncorrect() {
        let validator = DefaultVocabAnswerValidator()

        #expect(validator.matchesAnySynonym(answer: "paynt", translation: "free-throw lane / paint") == false)
        #expect(validator.matchesAnySynonym(answer: "key", translation: "free-throw lane / paint") == false)
    }

    @Test("matchesAnySynonym works with single translation (no synonyms)")
    func matchesAnySynonymSingleTranslation() {
        let validator = DefaultVocabAnswerValidator()

        #expect(validator.matchesAnySynonym(answer: "house", translation: "house") == true)
        #expect(validator.matchesAnySynonym(answer: "home", translation: "house") == false)
    }

    @Test("matchesAnySynonym handles three or more synonyms")
    func matchesAnySynonymMultipleSynonyms() {
        let validator = DefaultVocabAnswerValidator()

        let translation = "couch / sofa / settee"
        #expect(validator.matchesAnySynonym(answer: "couch", translation: translation) == true)
        #expect(validator.matchesAnySynonym(answer: "sofa", translation: translation) == true)
        #expect(validator.matchesAnySynonym(answer: "settee", translation: translation) == true)
        #expect(validator.matchesAnySynonym(answer: "chair", translation: translation) == false)
    }

    @Test("validatePtToEnAnswer accepts synonyms in meaning")
    func ptToEnAcceptsSynonymsInMeaning() {
        let validator = DefaultVocabAnswerValidator()
        let card = makeTestCard(meanings: ["free-throw lane / paint"])

        #expect(validator.validatePtToEnAnswer(card: card, answer: "paint") == true)
        #expect(validator.validatePtToEnAnswer(card: card, answer: "free-throw lane") == true)
        #expect(validator.validatePtToEnAnswer(card: card, answer: "free throw lane") == true)
        #expect(validator.validatePtToEnAnswer(card: card, answer: "key") == false)
    }

    // MARK: - Infinitive Verb Tests (PT→EN)

    @Test("matchesAnySynonym accepts infinitive verbs without 'to' prefix")
    func matchesAnySynonymAcceptsWithoutTo() {
        let validator = DefaultVocabAnswerValidator()

        // User types without "to", translation has "to"
        #expect(validator.matchesAnySynonym(answer: "blackmail", translation: "to blackmail") == true)
        #expect(validator.matchesAnySynonym(answer: "run", translation: "to run") == true)
        #expect(validator.matchesAnySynonym(answer: "eat", translation: "to eat") == true)

        // User types with "to", translation has "to" (exact match still works)
        #expect(validator.matchesAnySynonym(answer: "to blackmail", translation: "to blackmail") == true)
        #expect(validator.matchesAnySynonym(answer: "to run", translation: "to run") == true)
    }

    @Test("matchesAnySynonym handles infinitive verbs with synonyms")
    func matchesAnySynonymInfinitivesWithSynonyms() {
        let validator = DefaultVocabAnswerValidator()

        // Translation has synonyms, one is an infinitive
        let translation = "to run / to jog"
        #expect(validator.matchesAnySynonym(answer: "run", translation: translation) == true)
        #expect(validator.matchesAnySynonym(answer: "jog", translation: translation) == true)
        #expect(validator.matchesAnySynonym(answer: "to run", translation: translation) == true)
        #expect(validator.matchesAnySynonym(answer: "to jog", translation: translation) == true)
        #expect(validator.matchesAnySynonym(answer: "sprint", translation: translation) == false)
    }

    @Test("matchesAnySynonym handles multi-word infinitive verbs")
    func matchesAnySynonymMultiWordInfinitives() {
        let validator = DefaultVocabAnswerValidator()

        // Multi-word verb phrase
        #expect(validator.matchesAnySynonym(answer: "wake up", translation: "to wake up") == true)
        #expect(validator.matchesAnySynonym(answer: "to wake up", translation: "to wake up") == true)
        #expect(validator.matchesAnySynonym(answer: "get dressed", translation: "to get dressed") == true)
    }

    @Test("validatePtToEnAnswer accepts infinitive verbs without 'to' prefix")
    func ptToEnAcceptsInfinitivesWithoutTo() {
        let validator = DefaultVocabAnswerValidator()
        let card = makeTestCard(baseWord: "chantagear", meanings: ["to blackmail"])

        // Both with and without "to" should be accepted
        #expect(validator.validatePtToEnAnswer(card: card, answer: "to blackmail") == true)
        #expect(validator.validatePtToEnAnswer(card: card, answer: "blackmail") == true)
        #expect(validator.validatePtToEnAnswer(card: card, answer: "Blackmail") == true)
        #expect(validator.validatePtToEnAnswer(card: card, answer: "  blackmail  ") == true)

        // Incorrect answers still rejected
        #expect(validator.validatePtToEnAnswer(card: card, answer: "extort") == false)
    }

    @Test("matchesAnySynonym does not strip 'to' when not a prefix")
    func matchesAnySynonymDoesNotStripToInMiddle() {
        let validator = DefaultVocabAnswerValidator()

        // "to" in the middle of a word should not be affected
        #expect(validator.matchesAnySynonym(answer: "tomato", translation: "tomato") == true)
        #expect(validator.matchesAnySynonym(answer: "mato", translation: "tomato") == false)

        // "to" as part of a phrase (not infinitive)
        #expect(validator.matchesAnySynonym(answer: "back to back", translation: "back to back") == true)
    }

    // MARK: - Slash-Separated Alternatives Tests

    @Test("matchesAnySynonym handles slash-separated alternatives without spaces")
    func matchesAnySynonymSlashAlternativesNoSpaces() {
        let validator = DefaultVocabAnswerValidator()

        // Basic case: "change/transition" should accept both alternatives
        #expect(validator.matchesAnySynonym(answer: "change", translation: "change/transition") == true)
        #expect(validator.matchesAnySynonym(answer: "transition", translation: "change/transition") == true)
        #expect(validator.matchesAnySynonym(answer: "change/transition", translation: "change/transition") == true)

        // Incorrect answers should still be rejected
        #expect(validator.matchesAnySynonym(answer: "transform", translation: "change/transition") == false)
    }

    @Test("matchesAnySynonym handles slash alternatives with 'to' prefix")
    func matchesAnySynonymSlashAlternativesWithToPrefix() {
        let validator = DefaultVocabAnswerValidator()

        // "to change/transition" should accept:
        // - "to change/transition" (original)
        // - "to change" (prefix + first alt)
        // - "to transition" (prefix + second alt)
        // - "change" (first alt without prefix)
        // - "transition" (second alt without prefix)
        #expect(validator.matchesAnySynonym(answer: "to change/transition", translation: "to change/transition") == true)
        #expect(validator.matchesAnySynonym(answer: "to change", translation: "to change/transition") == true)
        #expect(validator.matchesAnySynonym(answer: "to transition", translation: "to change/transition") == true)
        #expect(validator.matchesAnySynonym(answer: "change", translation: "to change/transition") == true)
        #expect(validator.matchesAnySynonym(answer: "transition", translation: "to change/transition") == true)

        // Incorrect answers
        #expect(validator.matchesAnySynonym(answer: "to transform", translation: "to change/transition") == false)
    }

    @Test("matchesAnySynonym handles multiple slash alternatives")
    func matchesAnySynonymMultipleSlashAlternatives() {
        let validator = DefaultVocabAnswerValidator()

        // "a/b/c" should accept all three
        #expect(validator.matchesAnySynonym(answer: "a", translation: "a/b/c") == true)
        #expect(validator.matchesAnySynonym(answer: "b", translation: "a/b/c") == true)
        #expect(validator.matchesAnySynonym(answer: "c", translation: "a/b/c") == true)
        #expect(validator.matchesAnySynonym(answer: "a/b/c", translation: "a/b/c") == true)
        #expect(validator.matchesAnySynonym(answer: "d", translation: "a/b/c") == false)
    }

    @Test("matchesAnySynonym handles slash alternatives with prefix and suffix")
    func matchesAnySynonymSlashAlternativesWithPrefixAndSuffix() {
        let validator = DefaultVocabAnswerValidator()

        // "to fit into/onto something" should accept variations
        #expect(validator.matchesAnySynonym(answer: "to fit into something", translation: "to fit into/onto something") == true)
        #expect(validator.matchesAnySynonym(answer: "to fit onto something", translation: "to fit into/onto something") == true)
        #expect(validator.matchesAnySynonym(answer: "into", translation: "to fit into/onto something") == true)
        #expect(validator.matchesAnySynonym(answer: "onto", translation: "to fit into/onto something") == true)
    }

    @Test("matchesAnySynonym handles real data examples")
    func matchesAnySynonymRealDataExamples() {
        let validator = DefaultVocabAnswerValidator()

        // "to spread/penetrate" - from actual vocab data
        #expect(validator.matchesAnySynonym(answer: "spread", translation: "to spread/penetrate") == true)
        #expect(validator.matchesAnySynonym(answer: "penetrate", translation: "to spread/penetrate") == true)
        #expect(validator.matchesAnySynonym(answer: "to spread", translation: "to spread/penetrate") == true)
        #expect(validator.matchesAnySynonym(answer: "to penetrate", translation: "to spread/penetrate") == true)

        // "to fit into/onto" - from actual vocab data
        #expect(validator.matchesAnySynonym(answer: "fit into", translation: "to fit into/onto") == true)
        #expect(validator.matchesAnySynonym(answer: "fit onto", translation: "to fit into/onto") == true)
        #expect(validator.matchesAnySynonym(answer: "to fit into", translation: "to fit into/onto") == true)
        #expect(validator.matchesAnySynonym(answer: "to fit onto", translation: "to fit into/onto") == true)
    }

    @Test("matchesAnySynonym combines spaced synonyms with slash alternatives")
    func matchesAnySynonymCombinesSpacedAndSlash() {
        let validator = DefaultVocabAnswerValidator()

        // Combined: "to change/transition / to alter"
        let translation = "to change/transition / to alter"

        // From first spaced synonym (with slash alternatives)
        #expect(validator.matchesAnySynonym(answer: "change", translation: translation) == true)
        #expect(validator.matchesAnySynonym(answer: "transition", translation: translation) == true)
        #expect(validator.matchesAnySynonym(answer: "to change", translation: translation) == true)
        #expect(validator.matchesAnySynonym(answer: "to transition", translation: translation) == true)

        // From second spaced synonym
        #expect(validator.matchesAnySynonym(answer: "alter", translation: translation) == true)
        #expect(validator.matchesAnySynonym(answer: "to alter", translation: translation) == true)

        // Still rejects wrong answers
        #expect(validator.matchesAnySynonym(answer: "modify", translation: translation) == false)
    }

    @Test("validatePtToEnAnswer accepts slash-separated alternatives")
    func ptToEnAcceptsSlashAlternatives() {
        let validator = DefaultVocabAnswerValidator()
        let card = makeTestCard(baseWord: "mudar", meanings: ["to change/transition"])

        // All variations should be accepted
        #expect(validator.validatePtToEnAnswer(card: card, answer: "to change/transition") == true)
        #expect(validator.validatePtToEnAnswer(card: card, answer: "to change") == true)
        #expect(validator.validatePtToEnAnswer(card: card, answer: "to transition") == true)
        #expect(validator.validatePtToEnAnswer(card: card, answer: "change") == true)
        #expect(validator.validatePtToEnAnswer(card: card, answer: "transition") == true)

        // Case insensitive
        #expect(validator.validatePtToEnAnswer(card: card, answer: "Change") == true)
        #expect(validator.validatePtToEnAnswer(card: card, answer: "TRANSITION") == true)

        // Wrong answers rejected
        #expect(validator.validatePtToEnAnswer(card: card, answer: "transform") == false)
    }

    @Test("matchesAnySynonym is case insensitive for slash alternatives")
    func matchesAnySynonymSlashAlternativesCaseInsensitive() {
        let validator = DefaultVocabAnswerValidator()

        #expect(validator.matchesAnySynonym(answer: "CHANGE", translation: "to change/transition") == true)
        #expect(validator.matchesAnySynonym(answer: "Transition", translation: "to change/transition") == true)
        #expect(validator.matchesAnySynonym(answer: "TO CHANGE", translation: "to change/transition") == true)
    }

    // MARK: - Parenthetical Content Tests

    @Test("matchesAnySynonym strips parenthetical content from translations")
    func matchesAnySynonymStripsParentheticalContent() {
        let validator = DefaultVocabAnswerValidator()

        // "to go (well/badly)" should accept "to go" and "go"
        #expect(validator.matchesAnySynonym(answer: "to go", translation: "to go (well/badly)") == true)
        #expect(validator.matchesAnySynonym(answer: "go", translation: "to go (well/badly)") == true)

        // "to run (physical movement)" should accept "to run" and "run"
        #expect(validator.matchesAnySynonym(answer: "to run", translation: "to run (physical movement)") == true)
        #expect(validator.matchesAnySynonym(answer: "run", translation: "to run (physical movement)") == true)

        // "reins (for controlling a horse)" should accept "reins"
        #expect(validator.matchesAnySynonym(answer: "reins", translation: "reins (for controlling a horse)") == true)

        // Should still reject incorrect answers
        #expect(validator.matchesAnySynonym(answer: "walk", translation: "to go (well/badly)") == false)
    }

    @Test("matchesAnySynonym handles parenthetical content with synonyms")
    func matchesAnySynonymParentheticalWithSynonyms() {
        let validator = DefaultVocabAnswerValidator()

        // Translation with synonym separator and parenthetical
        let translation = "to go (well/badly) / to proceed"

        // Both base words should be accepted
        #expect(validator.matchesAnySynonym(answer: "to go", translation: translation) == true)
        #expect(validator.matchesAnySynonym(answer: "go", translation: translation) == true)
        #expect(validator.matchesAnySynonym(answer: "to proceed", translation: translation) == true)
        #expect(validator.matchesAnySynonym(answer: "proceed", translation: translation) == true)
    }

    @Test("validatePtToEnAnswer accepts answers without parenthetical context")
    func ptToEnAcceptsAnswersWithoutParentheticalContext() {
        let validator = DefaultVocabAnswerValidator()
        let card = makeTestCard(baseWord: "correr", meanings: ["to go (well/badly)"])

        // User types "to go" but stored translation is "to go (well/badly)"
        #expect(validator.validatePtToEnAnswer(card: card, answer: "to go") == true)
        #expect(validator.validatePtToEnAnswer(card: card, answer: "go") == true)

        // Full form also works
        #expect(validator.validatePtToEnAnswer(card: card, answer: "to go (well/badly)") == true)

        // Wrong answers rejected
        #expect(validator.validatePtToEnAnswer(card: card, answer: "to walk") == false)
    }
}
