import XCTest
import SwiftUI
import ViewInspector
@testable import ViaVeredaCore
@testable import ViaVeredaApp
import ViaVeredaUI

/// ViewInspector tests for VocabCardView and its sub-components
///
/// **Testing Strategy:**
/// - VocabCardHeaderView renders CEFR level badge correctly
/// - VocabPromptView shows Portuguese word correctly
/// - VocabPromptView shows instruction in typing state
/// - VocabPromptView shows correct feedback when answer is correct
/// - VocabPromptView shows incorrect feedback with strikethrough when wrong
/// - VocabInputView contains text field with correct identifier
/// - VocabActionButton disabled when input empty
/// - VocabActionButton enabled when input has text
/// - VocabCardView integration tests
final class VocabCardViewTests: XCTestCase {

    // MARK: - Test Data

    private func createMockCard(
        baseWord: String = "casa",
        gender: Gender = .feminine,
        cefrLevel: CEFRLevel = .a1,
        meanings: [VocabMeaning] = [
            VocabMeaning(english: "house", cefrLevel: .a1),
            VocabMeaning(english: "home", cefrLevel: .a1)
        ]
    ) -> VocabCard {
        VocabCard(
            id: "\(baseWord)-001",
            baseWord: baseWord,
            gender: gender,
            cefrLevel: cefrLevel,
            meanings: meanings
        )
    }

    // MARK: - VocabCardHeaderView Tests

    func testHeaderDisplaysCEFRLevel() throws {
        let view = VocabCardHeaderView(cefrLevel: .a1, direction: .ptToEn, isSpeaking: false, onSpeak: {})

        let texts = try view.inspect().findAll(ViewType.Text.self)
        let textStrings = try texts.map { try $0.string() }
        XCTAssertTrue(textStrings.contains("A1"), "Header should display the CEFR level")
    }

    func testHeaderDisplaysB2Level() throws {
        let view = VocabCardHeaderView(cefrLevel: .b2, direction: .ptToEn, isSpeaking: false, onSpeak: {})

        let texts = try view.inspect().findAll(ViewType.Text.self)
        let textStrings = try texts.map { try $0.string() }
        XCTAssertTrue(textStrings.contains("B2"), "Header should display B2 for .b2 level")
    }

    func testHeaderHasAccessibilityIdentifier() throws {
        let view = VocabCardHeaderView(cefrLevel: .a1, direction: .ptToEn, isSpeaking: false, onSpeak: {})

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "vocabCardHeader"))
    }

    // MARK: - VocabPromptView Tests (PT→EN)

    func testPromptShowsPortugueseWordInPtToEnDirection() throws {
        let view = VocabPromptView(
            direction: .ptToEn,
            promptText: "a casa",
            hudState: .typing,
            userAnswer: "",
            acceptedAnswers: "house / home",
            exampleSentence: nil,
            isExampleRevealed: .constant(false),
            isSpeaking: false,
            onSpeakExample: { _ in }
        )

        let portugueseWord = try view.inspect().find(viewWithAccessibilityIdentifier: "vocabPortugueseWord")
        XCTAssertEqual(try portugueseWord.text().string(), "a casa")
    }

    func testPromptShowsInstructionInTypingState() throws {
        let view = VocabPromptView(
            direction: .ptToEn,
            promptText: "a casa",
            hudState: .typing,
            userAnswer: "",
            acceptedAnswers: "house / home",
            exampleSentence: nil,
            isExampleRevealed: .constant(false),
            isSpeaking: false,
            onSpeakExample: { _ in }
        )

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "vocabPromptTyping"))
    }

    func testPromptShowsCorrectAnswerWhenCorrect() throws {
        let view = VocabPromptView(
            direction: .ptToEn,
            promptText: "a casa",
            hudState: .verified(isCorrect: true),
            userAnswer: "house",
            acceptedAnswers: "house / home",
            exampleSentence: nil,
            isExampleRevealed: .constant(false),
            isSpeaking: false,
            onSpeakExample: { _ in }
        )

        let correctAnswer = try view.inspect().find(viewWithAccessibilityIdentifier: "vocabAnswerCorrect")
        XCTAssertEqual(try correctAnswer.text().string(), "house")
    }

    func testPromptShowsIncorrectAnswerWhenWrong() throws {
        let view = VocabPromptView(
            direction: .ptToEn,
            promptText: "a casa",
            hudState: .verified(isCorrect: false),
            userAnswer: "car",
            acceptedAnswers: "house / home",
            exampleSentence: nil,
            isExampleRevealed: .constant(false),
            isSpeaking: false,
            onSpeakExample: { _ in }
        )

        // User's wrong answer should be shown
        let incorrectAnswer = try view.inspect().find(viewWithAccessibilityIdentifier: "vocabAnswerIncorrect")
        XCTAssertEqual(try incorrectAnswer.text().string(), "car")

        // Correct answer should also be shown
        let correctAnswer = try view.inspect().find(viewWithAccessibilityIdentifier: "vocabCorrectAnswer")
        XCTAssertEqual(try correctAnswer.text().string(), "house / home")
    }

    func testPromptHidesInstructionInVerifiedState() throws {
        let view = VocabPromptView(
            direction: .ptToEn,
            promptText: "a casa",
            hudState: .verified(isCorrect: true),
            userAnswer: "house",
            acceptedAnswers: "house / home",
            exampleSentence: nil,
            isExampleRevealed: .constant(false),
            isSpeaking: false,
            onSpeakExample: { _ in }
        )

        XCTAssertThrowsError(
            try view.inspect().find(viewWithAccessibilityIdentifier: "vocabPromptTyping"),
            "Instruction should be hidden in verified state"
        )
    }

    // MARK: - VocabPromptView Tests (EN→PT)

    func testPromptShowsEnglishWordInEnToPtDirection() throws {
        let view = VocabPromptView(
            direction: .enToPt,
            promptText: "house / home",
            hudState: .typing,
            userAnswer: "",
            acceptedAnswers: "a casa",
            exampleSentence: nil,
            isExampleRevealed: .constant(false),
            isSpeaking: false,
            onSpeakExample: { _ in }
        )

        let englishWord = try view.inspect().find(viewWithAccessibilityIdentifier: "vocabEnglishWord")
        XCTAssertEqual(try englishWord.text().string(), "house / home")
    }

    func testEnToPtPromptShowsInstructionInTypingState() throws {
        let view = VocabPromptView(
            direction: .enToPt,
            promptText: "house / home",
            hudState: .typing,
            userAnswer: "",
            acceptedAnswers: "a casa",
            exampleSentence: nil,
            isExampleRevealed: .constant(false),
            isSpeaking: false,
            onSpeakExample: { _ in }
        )

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "vocabPromptTyping"))
    }

    func testEnToPtPromptShowsCorrectAnswerWhenCorrect() throws {
        let view = VocabPromptView(
            direction: .enToPt,
            promptText: "house / home",
            hudState: .verified(isCorrect: true),
            userAnswer: "a casa",
            acceptedAnswers: "a casa",
            exampleSentence: nil,
            isExampleRevealed: .constant(false),
            isSpeaking: false,
            onSpeakExample: { _ in }
        )

        let correctAnswer = try view.inspect().find(viewWithAccessibilityIdentifier: "vocabAnswerCorrect")
        XCTAssertEqual(try correctAnswer.text().string(), "a casa")
    }

    func testEnToPtPromptShowsIncorrectAnswerWhenWrong() throws {
        let view = VocabPromptView(
            direction: .enToPt,
            promptText: "car",
            hudState: .verified(isCorrect: false),
            userAnswer: "a carro",
            acceptedAnswers: "o carro",
            exampleSentence: nil,
            isExampleRevealed: .constant(false),
            isSpeaking: false,
            onSpeakExample: { _ in }
        )

        // User's wrong answer should be shown
        let incorrectAnswer = try view.inspect().find(viewWithAccessibilityIdentifier: "vocabAnswerIncorrect")
        XCTAssertEqual(try incorrectAnswer.text().string(), "a carro")

        // Correct answer should also be shown
        let correctAnswer = try view.inspect().find(viewWithAccessibilityIdentifier: "vocabCorrectAnswer")
        XCTAssertEqual(try correctAnswer.text().string(), "o carro")
    }

    // MARK: - VocabInputView Tests

    func testInputViewContainsTextField() throws {
        @FocusState var isFocused: Bool
        let view = VocabInputView(
            inputText: .constant(""),
            isInputFocused: $isFocused,
            onSubmit: {}
        )

        let textField = try view.inspect().find(viewWithAccessibilityIdentifier: "vocabAnswerTextField")
        XCTAssertNoThrow(try textField.textField())
    }

    // MARK: - VocabActionButton Tests

    func testActionButtonDisabledWhenInputEmpty() throws {
        let view = VocabActionButton(
            hudState: .typing,
            isInputEmpty: true,
            onAction: {}
        )

        let button = try view.inspect().find(viewWithAccessibilityIdentifier: "vocabSubmitButton")
        XCTAssertTrue(try button.button().isDisabled(), "Button should be disabled when input is empty")
    }

    func testActionButtonEnabledWhenInputHasText() throws {
        let view = VocabActionButton(
            hudState: .typing,
            isInputEmpty: false,
            onAction: {}
        )

        let button = try view.inspect().find(viewWithAccessibilityIdentifier: "vocabSubmitButton")
        XCTAssertFalse(try button.button().isDisabled(), "Button should be enabled when input has text")
    }

    func testActionButtonShowsSubmitIdentifierInTypingState() throws {
        let view = VocabActionButton(
            hudState: .typing,
            isInputEmpty: false,
            onAction: {}
        )

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "vocabSubmitButton"))
    }

    func testActionButtonShowsContinueIdentifierInVerifiedState() throws {
        let view = VocabActionButton(
            hudState: .verified(isCorrect: true),
            isInputEmpty: false,
            onAction: {}
        )

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "vocabContinueButton"))
    }

    func testActionButtonAlwaysEnabledInVerifiedState() throws {
        let view = VocabActionButton(
            hudState: .verified(isCorrect: false),
            isInputEmpty: true, // Input empty but should still be enabled
            onAction: {}
        )

        let button = try view.inspect().find(viewWithAccessibilityIdentifier: "vocabContinueButton")
        XCTAssertFalse(try button.button().isDisabled(), "Continue button should always be enabled")
    }

    // MARK: - VocabCardView Integration Tests (PT→EN)

    func testVocabCardContainsHeader() throws {
        let card = createMockCard()
        let view = VocabCardView(
            card: card,
            direction: .ptToEn,
            hudState: .typing,
            userAnswer: "",
            isSpeaking: false,
            onSubmitAnswer: { _ in },
            onContinue: {},
            onSpeak: { _ in }
        )

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "vocabCardHeader"))
    }

    func testVocabCardContainsPortugueseWord() throws {
        let card = createMockCard()
        let view = VocabCardView(
            card: card,
            direction: .ptToEn,
            hudState: .typing,
            userAnswer: "",
            isSpeaking: false,
            onSubmitAnswer: { _ in },
            onContinue: {},
            onSpeak: { _ in }
        )

        let portugueseWord = try view.inspect().find(viewWithAccessibilityIdentifier: "vocabPortugueseWord")
        XCTAssertEqual(try portugueseWord.text().string(), "a casa")
    }

    func testVocabCardContainsTextFieldInTypingState() throws {
        let card = createMockCard()
        let view = VocabCardView(
            card: card,
            direction: .ptToEn,
            hudState: .typing,
            userAnswer: "",
            isSpeaking: false,
            onSubmitAnswer: { _ in },
            onContinue: {},
            onSpeak: { _ in }
        )

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "vocabAnswerTextField"))
    }

    func testVocabCardHidesTextFieldInVerifiedState() throws {
        let card = createMockCard()
        let view = VocabCardView(
            card: card,
            direction: .ptToEn,
            hudState: .verified(isCorrect: true),
            userAnswer: "house",
            isSpeaking: false,
            onSubmitAnswer: { _ in },
            onContinue: {},
            onSpeak: { _ in }
        )

        XCTAssertThrowsError(
            try view.inspect().find(viewWithAccessibilityIdentifier: "vocabAnswerTextField"),
            "TextField should be hidden in verified state"
        )
    }

    func testVocabCardShowsCorrectFeedback() throws {
        let card = createMockCard()
        let view = VocabCardView(
            card: card,
            direction: .ptToEn,
            hudState: .verified(isCorrect: true),
            userAnswer: "house",
            isSpeaking: false,
            onSubmitAnswer: { _ in },
            onContinue: {},
            onSpeak: { _ in }
        )

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "vocabAnswerCorrect"))
    }

    func testVocabCardShowsIncorrectFeedback() throws {
        let card = createMockCard()
        let view = VocabCardView(
            card: card,
            direction: .ptToEn,
            hudState: .verified(isCorrect: false),
            userAnswer: "car",
            isSpeaking: false,
            onSubmitAnswer: { _ in },
            onContinue: {},
            onSpeak: { _ in }
        )

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "vocabAnswerIncorrect"))
        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "vocabCorrectAnswer"))
    }

    func testVocabCardWithMasculineNoun() throws {
        let card = createMockCard(baseWord: "carro", gender: .masculine, meanings: [
            VocabMeaning(english: "car", cefrLevel: .a1)
        ])
        let view = VocabCardView(
            card: card,
            direction: .ptToEn,
            hudState: .typing,
            userAnswer: "",
            isSpeaking: false,
            onSubmitAnswer: { _ in },
            onContinue: {},
            onSpeak: { _ in }
        )

        let portugueseWord = try view.inspect().find(viewWithAccessibilityIdentifier: "vocabPortugueseWord")
        XCTAssertEqual(try portugueseWord.text().string(), "o carro", "Masculine nouns should use 'o' article")
    }

    // MARK: - VocabCardView Integration Tests (EN→PT)

    func testEnToPtVocabCardContainsHeader() throws {
        let card = createMockCard()
        let view = VocabCardView(
            card: card,
            direction: .enToPt,
            hudState: .typing,
            userAnswer: "",
            isSpeaking: false,
            onSubmitAnswer: { _ in },
            onContinue: {},
            onSpeak: { _ in }
        )

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "vocabCardHeader"))
    }

    func testEnToPtVocabCardShowsEnglishMeanings() throws {
        let card = createMockCard()
        let view = VocabCardView(
            card: card,
            direction: .enToPt,
            hudState: .typing,
            userAnswer: "",
            isSpeaking: false,
            onSubmitAnswer: { _ in },
            onContinue: {},
            onSpeak: { _ in }
        )

        let englishWord = try view.inspect().find(viewWithAccessibilityIdentifier: "vocabEnglishWord")
        XCTAssertEqual(try englishWord.text().string(), "house / home")
    }

    func testEnToPtVocabCardContainsTextFieldInTypingState() throws {
        let card = createMockCard()
        let view = VocabCardView(
            card: card,
            direction: .enToPt,
            hudState: .typing,
            userAnswer: "",
            isSpeaking: false,
            onSubmitAnswer: { _ in },
            onContinue: {},
            onSpeak: { _ in }
        )

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "vocabAnswerTextField"))
    }

    func testEnToPtVocabCardShowsCorrectFeedback() throws {
        let card = createMockCard()
        let view = VocabCardView(
            card: card,
            direction: .enToPt,
            hudState: .verified(isCorrect: true),
            userAnswer: "a casa",
            isSpeaking: false,
            onSubmitAnswer: { _ in },
            onContinue: {},
            onSpeak: { _ in }
        )

        let correctAnswer = try view.inspect().find(viewWithAccessibilityIdentifier: "vocabAnswerCorrect")
        XCTAssertEqual(try correctAnswer.text().string(), "a casa")
    }

    func testEnToPtVocabCardShowsIncorrectFeedbackWithPortuguese() throws {
        let card = createMockCard(baseWord: "carro", gender: .masculine, meanings: [
            VocabMeaning(english: "car", cefrLevel: .a1)
        ])
        let view = VocabCardView(
            card: card,
            direction: .enToPt,
            hudState: .verified(isCorrect: false),
            userAnswer: "a carro",
            isSpeaking: false,
            onSubmitAnswer: { _ in },
            onContinue: {},
            onSpeak: { _ in }
        )

        // User's wrong answer (wrong article) should be shown
        let incorrectAnswer = try view.inspect().find(viewWithAccessibilityIdentifier: "vocabAnswerIncorrect")
        XCTAssertEqual(try incorrectAnswer.text().string(), "a carro")

        // Correct answer (with correct article) should be shown
        let correctAnswer = try view.inspect().find(viewWithAccessibilityIdentifier: "vocabCorrectAnswer")
        XCTAssertEqual(try correctAnswer.text().string(), "o carro")
    }

    // MARK: - Example Sentence Filtering Tests

    /// Tests that example sentences containing the base word are filtered out
    /// to avoid giving away the answer.
    func testExampleSentenceFiltersOutBaseWord() throws {
        // Create a card where the first example contains the base word,
        // but the second example does not
        let card = VocabCard(
            id: "hashis-001",
            baseWord: "hashis",
            gender: .masculine,
            cefrLevel: .a1,
            meanings: [
                VocabMeaning(
                    english: "chopsticks",
                    cefrLevel: .a1,
                    context: "utensils",
                    examples: [
                        "Eu como com hashis.",  // Contains "hashis" - should be filtered
                        "É difícil comer sushi com eles."  // Does not contain "hashis" - should be selected
                    ]
                )
            ]
        )
        let view = VocabCardView(
            card: card,
            direction: .ptToEn,
            hudState: .verified(isCorrect: true),
            userAnswer: "chopsticks",
            isSpeaking: false,
            onSubmitAnswer: { _ in },
            onContinue: {},
            onSpeak: { _ in }
        )

        // The example sentence shown should be the one without the base word
        let exampleView = try view.inspect().find(viewWithAccessibilityIdentifier: "vocabExampleSentence")
        let texts = try exampleView.findAll(ViewType.Text.self)
        let exampleText = try texts.first?.string() ?? ""
        XCTAssertEqual(exampleText, "É difícil comer sushi com eles.", "Should select example without the base word")
        XCTAssertFalse(exampleText.lowercased().contains("hashis"), "Example should not contain the base word")
    }

    /// Tests that when all examples contain the base word, fallback to first example
    func testExampleSentenceFallsBackWhenAllContainBaseWord() throws {
        // Create a card where all examples contain the base word
        let card = VocabCard(
            id: "casa-002",
            baseWord: "casa",
            gender: .feminine,
            cefrLevel: .a1,
            meanings: [
                VocabMeaning(
                    english: "house",
                    cefrLevel: .a1,
                    context: "building",
                    examples: [
                        "A casa é grande.",  // Contains "casa"
                        "Minha casa é bonita."  // Also contains "casa"
                    ]
                )
            ]
        )
        let view = VocabCardView(
            card: card,
            direction: .ptToEn,
            hudState: .verified(isCorrect: true),
            userAnswer: "house",
            isSpeaking: false,
            onSubmitAnswer: { _ in },
            onContinue: {},
            onSpeak: { _ in }
        )

        // When all examples contain the word, should fall back to the first example
        let exampleView = try view.inspect().find(viewWithAccessibilityIdentifier: "vocabExampleSentence")
        let texts = try exampleView.findAll(ViewType.Text.self)
        let exampleText = try texts.first?.string() ?? ""
        XCTAssertEqual(exampleText, "A casa é grande.", "Should fall back to first example when all contain base word")
    }

    /// Tests case-insensitive filtering of base word in examples
    func testExampleSentenceFilteringIsCaseInsensitive() throws {
        // Create a card where example has the word in different case
        let card = VocabCard(
            id: "carro-002",
            baseWord: "carro",
            gender: .masculine,
            cefrLevel: .a1,
            meanings: [
                VocabMeaning(
                    english: "car",
                    cefrLevel: .a1,
                    context: "vehicle",
                    examples: [
                        "O CARRO é vermelho.",  // Contains "CARRO" (uppercase) - should be filtered
                        "Ele dirige muito rápido."  // Does not contain "carro" - should be selected
                    ]
                )
            ]
        )
        let view = VocabCardView(
            card: card,
            direction: .ptToEn,
            hudState: .verified(isCorrect: true),
            userAnswer: "car",
            isSpeaking: false,
            onSubmitAnswer: { _ in },
            onContinue: {},
            onSpeak: { _ in }
        )

        // The example should filter case-insensitively
        let exampleView = try view.inspect().find(viewWithAccessibilityIdentifier: "vocabExampleSentence")
        let texts = try exampleView.findAll(ViewType.Text.self)
        let exampleText = try texts.first?.string() ?? ""
        XCTAssertEqual(exampleText, "Ele dirige muito rápido.", "Should filter case-insensitively")
    }

    /// Tests filtering across multiple meanings
    func testExampleSentenceFiltersAcrossMeanings() throws {
        // First meaning has only examples with base word,
        // second meaning has an example without base word
        let card = VocabCard(
            id: "quadra-002",
            baseWord: "quadra",
            gender: .feminine,
            cefrLevel: .a1,
            meanings: [
                VocabMeaning(
                    english: "court",
                    cefrLevel: .a1,
                    context: "sports",
                    examples: ["Jogamos na quadra."]  // Contains "quadra"
                ),
                VocabMeaning(
                    english: "block",
                    cefrLevel: .a1,
                    context: "distance",
                    examples: ["O restaurante fica a duas ruas daqui."]  // Does not contain "quadra"
                )
            ]
        )
        let view = VocabCardView(
            card: card,
            direction: .ptToEn,
            hudState: .verified(isCorrect: true),
            userAnswer: "court",
            isSpeaking: false,
            onSubmitAnswer: { _ in },
            onContinue: {},
            onSpeak: { _ in }
        )

        // Should skip first meaning's examples and find the safe one in second meaning
        let exampleView = try view.inspect().find(viewWithAccessibilityIdentifier: "vocabExampleSentence")
        let texts = try exampleView.findAll(ViewType.Text.self)
        let exampleText = try texts.first?.string() ?? ""
        XCTAssertEqual(exampleText, "O restaurante fica a duas ruas daqui.", "Should search across all meanings for safe example")
    }

    // MARK: - Long Text Display Tests

    /// Test that long example sentences display in full without truncation
    func testExampleSentenceDisplaysLongTextWithoutTruncation() throws {
        let longSentence = "A sentenca transitou em julgado apos o prazo para recurso ter expirado sem que nenhuma das partes apresentasse apelacao."
        let view = VocabExampleSentenceView(
            example: longSentence,
            isSpeaking: false,
            onSpeak: {}
        )

        let texts = try view.inspect().findAll(ViewType.Text.self)
        let displayedText = try texts.first?.string() ?? ""

        // Verify the full sentence is displayed (not truncated)
        XCTAssertEqual(displayedText, longSentence, "Long sentences should display in full without truncation")
        XCTAssertFalse(displayedText.contains("..."), "Text should not be truncated with ellipsis")
    }

    /// Test that VocabExampleSentenceView correctly displays example text
    func testVocabExampleSentenceViewDisplaysText() throws {
        let view = VocabExampleSentenceView(
            example: "Eu como com hashis.",
            isSpeaking: false,
            onSpeak: {}
        )

        let texts = try view.inspect().findAll(ViewType.Text.self)
        XCTAssertEqual(try texts.first?.string(), "Eu como com hashis.")
    }

    /// Test that VocabExampleSentenceView has a speak button
    func testVocabExampleSentenceViewHasSpeakButton() throws {
        let view = VocabExampleSentenceView(
            example: "Eu como com hashis.",
            isSpeaking: false,
            onSpeak: {}
        )

        XCTAssertNoThrow(
            try view.inspect().find(viewWithAccessibilityIdentifier: "speakExampleButton"),
            "Example sentence view should have a speak button"
        )
    }

    /// Test that speak button triggers callback with correct text
    func testVocabExampleSentenceViewSpeakButtonTriggersCallback() throws {
        var spokenText: String?
        let view = VocabExampleSentenceView(
            example: "Eu como com hashis.",
            isSpeaking: false,
            onSpeak: { spokenText = "Eu como com hashis." }
        )

        let button = try view.inspect().find(viewWithAccessibilityIdentifier: "speakExampleButton")
        try button.button().tap()

        XCTAssertEqual(spokenText, "Eu como com hashis.", "Speak button should trigger callback")
    }

    /// Test that VocabCardView passes speak callback to example sentence
    func testVocabCardViewPassesSpeakCallbackToExampleSentence() throws {
        var spokenText: String?
        let card = VocabCard(
            id: "test-001",
            baseWord: "teste",
            gender: .masculine,
            cefrLevel: .a1,
            meanings: [
                VocabMeaning(
                    english: "test",
                    cefrLevel: .a1,
                    context: "general",
                    examples: ["Isso e um exemplo."]  // Safe example without "teste"
                )
            ]
        )
        let view = VocabCardView(
            card: card,
            direction: .ptToEn,
            hudState: .verified(isCorrect: true),
            userAnswer: "test",
            isSpeaking: false,
            onSubmitAnswer: { _ in },
            onContinue: {},
            onSpeak: { text in spokenText = text }
        )

        // Find the speak button for the example sentence
        let speakButton = try view.inspect().find(viewWithAccessibilityIdentifier: "speakExampleButton")
        try speakButton.button().tap()

        XCTAssertEqual(spokenText, "Isso e um exemplo.", "Speak button should call onSpeak with example text")
    }

    // MARK: - Direction-Based Example Sentence Tests

    /// Tests that PT->EN direction SHOWS example sentences (touch-to-reveal hint visible)
    /// This is the expected behavior since examples are in Portuguese and help the user
    /// understand the context when translating to English.
    func testPtToEnDirectionShowsExampleSentenceHint() throws {
        let card = VocabCard(
            id: "quadra-001",
            baseWord: "quadra",
            gender: .feminine,
            cefrLevel: .a1,
            meanings: [
                VocabMeaning(
                    english: "court",
                    cefrLevel: .a1,
                    context: "sports",
                    examples: ["Eles estao treinando na quadra de volei."]
                )
            ]
        )
        let view = VocabCardView(
            card: card,
            direction: .ptToEn,
            hudState: .typing,
            userAnswer: "",
            isSpeaking: false,
            onSubmitAnswer: { _ in },
            onContinue: {},
            onSpeak: { _ in }
        )

        // PT->EN should show the touch-to-reveal hint (example is available)
        XCTAssertNoThrow(
            try view.inspect().find(viewWithAccessibilityIdentifier: "vocabTouchToRevealHint"),
            "PT->EN direction should show touch-to-reveal hint for example sentence"
        )
    }

    /// Tests that EN->PT direction does NOT show example sentences
    /// This is critical because examples are in Portuguese and would reveal the answer.
    func testEnToPtDirectionHidesExampleSentence() throws {
        let card = VocabCard(
            id: "quadra-001",
            baseWord: "quadra",
            gender: .feminine,
            cefrLevel: .a1,
            meanings: [
                VocabMeaning(
                    english: "court",
                    cefrLevel: .a1,
                    context: "sports",
                    examples: ["Eles estao treinando na quadra de volei."]
                )
            ]
        )
        let view = VocabCardView(
            card: card,
            direction: .enToPt,
            hudState: .typing,
            userAnswer: "",
            isSpeaking: false,
            onSubmitAnswer: { _ in },
            onContinue: {},
            onSpeak: { _ in }
        )

        // EN->PT should NOT show the touch-to-reveal hint (no example available)
        XCTAssertThrowsError(
            try view.inspect().find(viewWithAccessibilityIdentifier: "vocabTouchToRevealHint"),
            "EN->PT direction should NOT show touch-to-reveal hint (examples would reveal answer)"
        )
    }

    /// Tests that EN->PT direction hides example even in verified state (correct)
    func testEnToPtDirectionHidesExampleInVerifiedCorrectState() throws {
        let card = VocabCard(
            id: "quadra-001",
            baseWord: "quadra",
            gender: .feminine,
            cefrLevel: .a1,
            meanings: [
                VocabMeaning(
                    english: "court",
                    cefrLevel: .a1,
                    context: "sports",
                    examples: ["Eles estao treinando na quadra de volei."]
                )
            ]
        )
        let view = VocabCardView(
            card: card,
            direction: .enToPt,
            hudState: .verified(isCorrect: true),
            userAnswer: "a quadra",
            isSpeaking: false,
            onSubmitAnswer: { _ in },
            onContinue: {},
            onSpeak: { _ in }
        )

        // EN->PT should NOT show example sentence even after answering correctly
        XCTAssertThrowsError(
            try view.inspect().find(viewWithAccessibilityIdentifier: "vocabExampleSentence"),
            "EN->PT direction should NOT show example sentence even in verified state"
        )
    }

    /// Tests that EN->PT direction hides example even in verified state (incorrect)
    func testEnToPtDirectionHidesExampleInVerifiedIncorrectState() throws {
        let card = VocabCard(
            id: "quadra-001",
            baseWord: "quadra",
            gender: .feminine,
            cefrLevel: .a1,
            meanings: [
                VocabMeaning(
                    english: "court",
                    cefrLevel: .a1,
                    context: "sports",
                    examples: ["Eles estao treinando na quadra de volei."]
                )
            ]
        )
        let view = VocabCardView(
            card: card,
            direction: .enToPt,
            hudState: .verified(isCorrect: false),
            userAnswer: "o quadra",
            isSpeaking: false,
            onSubmitAnswer: { _ in },
            onContinue: {},
            onSpeak: { _ in }
        )

        // EN->PT should NOT show example sentence even after answering incorrectly
        XCTAssertThrowsError(
            try view.inspect().find(viewWithAccessibilityIdentifier: "vocabExampleSentence"),
            "EN->PT direction should NOT show example sentence even when incorrect"
        )
    }

    /// Tests that PT->EN direction shows example in verified correct state
    func testPtToEnDirectionShowsExampleInVerifiedCorrectState() throws {
        let card = VocabCard(
            id: "quadra-001",
            baseWord: "quadra",
            gender: .feminine,
            cefrLevel: .a1,
            meanings: [
                VocabMeaning(
                    english: "court",
                    cefrLevel: .a1,
                    context: "sports",
                    examples: ["O restaurante fica a duas ruas daqui."]  // Safe example without "quadra"
                )
            ]
        )
        let view = VocabCardView(
            card: card,
            direction: .ptToEn,
            hudState: .verified(isCorrect: true),
            userAnswer: "court",
            isSpeaking: false,
            onSubmitAnswer: { _ in },
            onContinue: {},
            onSpeak: { _ in }
        )

        // PT->EN should show example sentence in verified state
        let exampleView = try view.inspect().find(viewWithAccessibilityIdentifier: "vocabExampleSentence")
        let texts = try exampleView.findAll(ViewType.Text.self)
        XCTAssertEqual(try texts.first?.string(), "O restaurante fica a duas ruas daqui.")
    }
}
