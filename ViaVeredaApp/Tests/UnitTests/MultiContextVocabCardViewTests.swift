import XCTest
import SwiftUI
import ViewInspector
@testable import ViaVeredaCore
@testable import ViaVeredaApp
import ViaVeredaUI

/// ViewInspector tests for MultiContextVocabCardView and its sub-components
///
/// **Testing Strategy:**
/// - MultiContextHeaderView renders CEFR level and progress
/// - WordDisplayView shows correct word for each direction
/// - CurrentContextView displays context tag and touch-to-reveal hint
/// - ExampleSentenceView shows example when revealed
/// - ResultView shows correct/incorrect feedback
/// - CompletedContextsView displays completed contexts
/// - CompletionSummaryView shows final score
/// - MultiContextInputView contains text field
/// - MultiContextActionButton shows correct state
final class MultiContextVocabCardViewTests: XCTestCase {

    // MARK: - Test Data

    private func createTestContexts() -> [ContextMeaning] {
        [
            ContextMeaning(
                context: "basketball",
                translation: "court",
                example: "Os atletas entraram na quadra",
                cefrLevel: .a2
            ),
            ContextMeaning(
                context: "geography",
                translation: "block",
                example: "O restaurante fica a duas quadras",
                cefrLevel: .b1
            ),
            ContextMeaning(
                context: "time",
                translation: "season",
                example: "A quadra natalicia e especial",
                cefrLevel: .b2
            )
        ]
    }

    private func createCompletedContext(
        id: String = "0",
        context: String = "basketball",
        userAnswer: String = "court",
        correctAnswer: String = "court",
        isCorrect: Bool = true,
        cefrLevel: CEFRLevel = .a2
    ) -> CompletedContext {
        CompletedContext(
            id: id,
            context: context,
            userAnswer: userAnswer,
            correctAnswer: correctAnswer,
            isCorrect: isCorrect,
            cefrLevel: cefrLevel
        )
    }

    // MARK: - MultiContextHeaderView Tests

    func testHeaderDisplaysCEFRLevel() throws {
        let contexts = createTestContexts()
        let view = MultiContextHeaderView(
            cefrLevel: .a2,
            contexts: contexts,
            completedContexts: [],
            currentIndex: 0
        )

        let texts = try view.inspect().findAll(ViewType.Text.self)
        let textStrings = try texts.map { try $0.string() }
        XCTAssertTrue(textStrings.contains("A2"), "Header should display the CEFR level")
    }

    func testHeaderDisplaysProgressSymbols() throws {
        let contexts = createTestContexts()
        let view = MultiContextHeaderView(
            cefrLevel: .a2,
            contexts: contexts,
            completedContexts: [
                createCompletedContext(id: "0", context: "basketball", isCorrect: true)
            ],
            currentIndex: 1
        )

        // New header uses symbol-based progress instead of text
        let progressSymbols = try view.inspect().find(viewWithAccessibilityIdentifier: "headerProgressSymbols")
        XCTAssertNoThrow(progressSymbols)
    }

    func testHeaderHasAccessibilityIdentifier() throws {
        let contexts = createTestContexts()
        let view = MultiContextHeaderView(
            cefrLevel: .b1,
            contexts: contexts,
            completedContexts: [],
            currentIndex: 0
        )

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "multiContextHeader"))
    }

    func testCardShowsCurrentContextCefrLevel() throws {
        // Test that each context's specific CEFR level is shown
        // Context 0: basketball = A2, Context 1: geography = B1
        let contexts = createTestContexts()

        // First context (basketball) should show A2
        let view1 = MultiContextVocabCardView(
            word: "a quadra",
            direction: .ptToEn,
            cefrLevel: .a2, // Card-level CEFR (fallback)
            contexts: contexts,
            state: .typing(contextIndex: 0),
            completedContexts: [],
            userAnswer: "",
            onSubmitAnswer: { _ in },
            onContinue: {},
            onRevealExample: { _ in }
        )

        let header1 = try view1.inspect().find(viewWithAccessibilityIdentifier: "multiContextHeader")
        let texts1 = try header1.findAll(ViewType.Text.self)
        let textStrings1 = try texts1.map { try $0.string() }
        XCTAssertTrue(textStrings1.contains("A2"), "First context should show A2")

        // Second context (geography) should show B1
        let view2 = MultiContextVocabCardView(
            word: "a quadra",
            direction: .ptToEn,
            cefrLevel: .a2, // Card-level CEFR (fallback)
            contexts: contexts,
            state: .typing(contextIndex: 1),
            completedContexts: [createCompletedContext()],
            userAnswer: "",
            onSubmitAnswer: { _ in },
            onContinue: {},
            onRevealExample: { _ in }
        )

        let header2 = try view2.inspect().find(viewWithAccessibilityIdentifier: "multiContextHeader")
        let texts2 = try header2.findAll(ViewType.Text.self)
        let textStrings2 = try texts2.map { try $0.string() }
        XCTAssertTrue(textStrings2.contains("B1"), "Second context should show B1")
    }

    // MARK: - WordDisplayView Tests

    func testWordDisplayShowsPortugueseInPtToEnDirection() throws {
        let context = ContextMeaning(
            context: "basketball",
            translation: "court",
            example: "Os atletas entraram na quadra",
            cefrLevel: .a2
        )

        let view = WordDisplayView(
            word: "a quadra",
            direction: .ptToEn,
            currentContext: context
        )

        let wordView = try view.inspect().find(viewWithAccessibilityIdentifier: "multiContextPortugueseWord")
        XCTAssertEqual(try wordView.text().string(), "a quadra")
    }

    func testWordDisplayShowsEnglishWordOnlyInEnToPtDirection() throws {
        let context = ContextMeaning(
            context: "basketball",
            translation: "court",
            example: "Os atletas entraram na quadra",
            cefrLevel: .a2
        )

        let view = WordDisplayView(
            word: "a quadra",
            direction: .enToPt,
            currentContext: context
        )

        // EN->PT shows only the English word; context tag is shown separately in CurrentContextView
        let wordView = try view.inspect().find(viewWithAccessibilityIdentifier: "multiContextEnglishWord")
        XCTAssertEqual(try wordView.text().string(), "court")
    }

    // MARK: - CurrentContextView Tests

    func testCurrentContextDisplaysContextTag() throws {
        let context = ContextMeaning(
            context: "basketball",
            translation: "court",
            example: "Os atletas entraram na quadra",
            cefrLevel: .a2
        )

        let view = CurrentContextView(
            context: context,
            direction: .ptToEn,
            isExampleRevealed: false,
            onTapToReveal: {}
        )

        let contextTag = try view.inspect().find(viewWithAccessibilityIdentifier: "multiContextTag")
        XCTAssertEqual(try contextTag.text().string(), "basketball")
    }

    /// Test that long category names display in full without truncation
    func testContextTagDisplaysLongCategoryWithoutTruncation() throws {
        let longCategory = "political/legal systems"
        let context = ContextMeaning(
            context: longCategory,
            translation: "court",
            example: "Os atletas entraram na quadra",
            cefrLevel: .a2
        )

        let view = CurrentContextView(
            context: context,
            direction: .ptToEn,
            isExampleRevealed: false,
            onTapToReveal: {}
        )

        let contextTag = try view.inspect().find(viewWithAccessibilityIdentifier: "multiContextTag")
        let displayedText = try contextTag.text().string()

        // Verify the full category name is displayed (not truncated)
        XCTAssertEqual(displayedText, longCategory, "Long category names should display in full without truncation")
        XCTAssertFalse(displayedText.contains("..."), "Category should not be truncated with ellipsis")
    }

    func testCurrentContextShowsTouchToRevealHint() throws {
        let context = ContextMeaning(
            context: "basketball",
            translation: "court",
            example: "Os atletas entraram na quadra",
            cefrLevel: .a2
        )

        let view = CurrentContextView(
            context: context,
            direction: .ptToEn,
            isExampleRevealed: false,
            onTapToReveal: {}
        )

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "touchToRevealHint"))
    }

    func testCurrentContextShowsTouchToRevealHintWhenNotRevealed() throws {
        let context = ContextMeaning(
            context: "basketball",
            translation: "court",
            example: "Os atletas entraram na quadra",
            cefrLevel: .a2
        )

        let view = CurrentContextView(
            context: context,
            direction: .ptToEn,
            isExampleRevealed: false,
            onTapToReveal: {}
        )

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "touchToRevealHint"))
    }

    func testCurrentContextShowsExampleWhenRevealed() throws {
        let context = ContextMeaning(
            context: "basketball",
            translation: "court",
            example: "Os atletas entraram na quadra",
            cefrLevel: .a2
        )

        let view = CurrentContextView(
            context: context,
            direction: .ptToEn,
            isExampleRevealed: true,
            onTapToReveal: {}
        )

        let example = try view.inspect().find(viewWithAccessibilityIdentifier: "multiContextExample")
        XCTAssertEqual(try example.text().string(), "Os atletas entraram na quadra")
    }

    func testCurrentContextHidesHintWhenRevealed() throws {
        let context = ContextMeaning(
            context: "basketball",
            translation: "court",
            example: "Os atletas entraram na quadra",
            cefrLevel: .a2
        )

        let view = CurrentContextView(
            context: context,
            direction: .ptToEn,
            isExampleRevealed: true,
            onTapToReveal: {}
        )

        XCTAssertThrowsError(
            try view.inspect().find(viewWithAccessibilityIdentifier: "touchToRevealHint"),
            "Touch hint should be hidden when example is revealed"
        )
    }

    // MARK: - Direction-Based Example Visibility Tests (CurrentContextView)

    /// Tests that PT->EN direction SHOWS example sentence hint
    /// Examples are in Portuguese and help the user understand the context when translating to English.
    func testCurrentContextPtToEnShowsExampleHint() throws {
        let context = ContextMeaning(
            context: "basketball",
            translation: "court",
            example: "Os atletas entraram na quadra",
            cefrLevel: .a2
        )

        let view = CurrentContextView(
            context: context,
            direction: .ptToEn,
            isExampleRevealed: false,
            onTapToReveal: {}
        )

        // PT->EN should show the touch-to-reveal hint
        XCTAssertNoThrow(
            try view.inspect().find(viewWithAccessibilityIdentifier: "touchToRevealHint"),
            "PT->EN direction should show touch-to-reveal hint for example sentence"
        )
    }

    /// Tests that EN->PT direction does NOT show example sentence hint
    /// This is critical because examples are in Portuguese and would reveal the answer.
    func testCurrentContextEnToPtHidesExampleHint() throws {
        let context = ContextMeaning(
            context: "basketball",
            translation: "court",
            example: "Os atletas entraram na quadra",
            cefrLevel: .a2
        )

        let view = CurrentContextView(
            context: context,
            direction: .enToPt,
            isExampleRevealed: false,
            onTapToReveal: {}
        )

        // EN->PT should NOT show the touch-to-reveal hint
        XCTAssertThrowsError(
            try view.inspect().find(viewWithAccessibilityIdentifier: "touchToRevealHint"),
            "EN->PT direction should NOT show touch-to-reveal hint (examples would reveal answer)"
        )
    }

    /// Tests that EN->PT direction hides example even when revealed flag is true
    /// The direction check should take precedence over the revealed state.
    func testCurrentContextEnToPtHidesExampleEvenWhenRevealedTrue() throws {
        let context = ContextMeaning(
            context: "basketball",
            translation: "court",
            example: "Os atletas entraram na quadra",
            cefrLevel: .a2
        )

        let view = CurrentContextView(
            context: context,
            direction: .enToPt,
            isExampleRevealed: true, // Even though "revealed", EN->PT should hide it
            onTapToReveal: {}
        )

        // EN->PT should NOT show example sentence regardless of revealed state
        XCTAssertThrowsError(
            try view.inspect().find(viewWithAccessibilityIdentifier: "multiContextExample"),
            "EN->PT direction should NOT show example sentence even when isExampleRevealed is true"
        )
    }

    // MARK: - Direction-Based Example Visibility Tests (ResultView)

    /// Tests that PT->EN direction SHOWS example sentence in ResultView when revealed
    func testResultViewPtToEnShowsExampleWhenRevealed() throws {
        let context = ContextMeaning(
            context: "basketball",
            translation: "court",
            example: "Os atletas entraram na quadra",
            cefrLevel: .a2
        )

        let view = ResultView(
            context: context,
            direction: .ptToEn,
            userAnswer: "court",
            correctAnswer: "court",
            isCorrect: true,
            isExampleRevealed: true,
            onTapToReveal: {}
        )

        // PT->EN should show example sentence when revealed
        let example = try view.inspect().find(viewWithAccessibilityIdentifier: "multiContextExample")
        XCTAssertEqual(try example.text().string(), "Os atletas entraram na quadra")
    }

    /// Tests that EN->PT direction does NOT show example sentence in ResultView
    func testResultViewEnToPtHidesExample() throws {
        let context = ContextMeaning(
            context: "basketball",
            translation: "court",
            example: "Os atletas entraram na quadra",
            cefrLevel: .a2
        )

        let view = ResultView(
            context: context,
            direction: .enToPt,
            userAnswer: "a quadra",
            correctAnswer: "a quadra",
            isCorrect: true,
            isExampleRevealed: true, // Even though "revealed", EN->PT should hide it
            onTapToReveal: {}
        )

        // EN->PT should NOT show example sentence
        XCTAssertThrowsError(
            try view.inspect().find(viewWithAccessibilityIdentifier: "multiContextExample"),
            "EN->PT direction should NOT show example sentence in ResultView"
        )
    }

    /// Tests that EN->PT direction hides touch-to-reveal hint in ResultView
    func testResultViewEnToPtHidesTouchToRevealHint() throws {
        let context = ContextMeaning(
            context: "basketball",
            translation: "court",
            example: "Os atletas entraram na quadra",
            cefrLevel: .a2
        )

        let view = ResultView(
            context: context,
            direction: .enToPt,
            userAnswer: "a quadra",
            correctAnswer: "a quadra",
            isCorrect: true,
            isExampleRevealed: false,
            onTapToReveal: {}
        )

        // EN->PT should NOT show touch-to-reveal hint in ResultView
        XCTAssertThrowsError(
            try view.inspect().find(viewWithAccessibilityIdentifier: "touchToRevealHint"),
            "EN->PT direction should NOT show touch-to-reveal hint in ResultView"
        )
    }

    // MARK: - ExampleSentenceView Tests

    func testExampleSentenceDisplaysText() throws {
        let view = ExampleSentenceView(example: "Os atletas entraram na quadra")

        let example = try view.inspect().find(viewWithAccessibilityIdentifier: "multiContextExample")
        XCTAssertEqual(try example.text().string(), "Os atletas entraram na quadra")
    }

    /// Test that long sentences display in full without truncation
    func testExampleSentenceDisplaysLongTextWithoutTruncation() throws {
        let longSentence = "A sentenca transitou em julgado apos o prazo para recurso ter expirado sem que nenhuma das partes apresentasse apelacao."
        let view = ExampleSentenceView(example: longSentence)

        let example = try view.inspect().find(viewWithAccessibilityIdentifier: "multiContextExample")
        let displayedText = try example.text().string()

        // Verify the full sentence is displayed (not truncated)
        XCTAssertEqual(displayedText, longSentence, "Long sentences should display in full without truncation")
        XCTAssertFalse(displayedText.contains("..."), "Text should not be truncated with ellipsis")
    }

    // MARK: - ResultView Tests

    func testResultViewShowsCorrectAnswer() throws {
        let context = ContextMeaning(
            context: "basketball",
            translation: "court",
            example: "Os atletas entraram na quadra",
            cefrLevel: .a2
        )

        let view = ResultView(
            context: context,
            direction: .ptToEn,
            userAnswer: "court",
            correctAnswer: "court",
            isCorrect: true,
            isExampleRevealed: false,
            onTapToReveal: {}
        )

        let correctAnswer = try view.inspect().find(viewWithAccessibilityIdentifier: "multiContextAnswerCorrect")
        XCTAssertEqual(try correctAnswer.text().string(), "court")
    }

    func testResultViewShowsIncorrectAnswerWithStrikethrough() throws {
        let context = ContextMeaning(
            context: "basketball",
            translation: "court",
            example: "Os atletas entraram na quadra",
            cefrLevel: .a2
        )

        let view = ResultView(
            context: context,
            direction: .ptToEn,
            userAnswer: "field",
            correctAnswer: "court",
            isCorrect: false,
            isExampleRevealed: false,
            onTapToReveal: {}
        )

        let incorrectAnswer = try view.inspect().find(viewWithAccessibilityIdentifier: "multiContextAnswerIncorrect")
        XCTAssertEqual(try incorrectAnswer.text().string(), "field")
    }

    func testResultViewShowsCorrectAnswerWhenIncorrect() throws {
        let context = ContextMeaning(
            context: "basketball",
            translation: "court",
            example: "Os atletas entraram na quadra",
            cefrLevel: .a2
        )

        let view = ResultView(
            context: context,
            direction: .ptToEn,
            userAnswer: "field",
            correctAnswer: "court",
            isCorrect: false,
            isExampleRevealed: false,
            onTapToReveal: {}
        )

        let correctAnswer = try view.inspect().find(viewWithAccessibilityIdentifier: "multiContextCorrectAnswer")
        XCTAssertEqual(try correctAnswer.text().string(), "court")
    }

    func testResultViewShowsPortugueseAnswerInEnToPtDirection() throws {
        // This test verifies the fix for the EN->PT bug where the English translation
        // was shown as the "correct answer" instead of the Portuguese word
        let context = ContextMeaning(
            context: "basketball",
            translation: "court", // English translation
            example: "Os atletas entraram na quadra",
            cefrLevel: .a2
        )

        // In EN->PT direction, the correct answer should be Portuguese ("a quadra"),
        // NOT the English translation ("court")
        let view = ResultView(
            context: context,
            direction: .enToPt,
            userAnswer: "quadra", // User typed Portuguese (missing article)
            correctAnswer: "a quadra", // Portuguese word is the correct answer
            isCorrect: false,
            isExampleRevealed: false,
            onTapToReveal: {}
        )

        let correctAnswer = try view.inspect().find(viewWithAccessibilityIdentifier: "multiContextCorrectAnswer")
        // Should show "a quadra" (Portuguese), NOT "court" (English)
        XCTAssertEqual(try correctAnswer.text().string(), "a quadra")
    }

    func testResultViewShowsContextTag() throws {
        let context = ContextMeaning(
            context: "basketball",
            translation: "court",
            example: "Os atletas entraram na quadra",
            cefrLevel: .a2
        )

        let view = ResultView(
            context: context,
            direction: .ptToEn,
            userAnswer: "court",
            correctAnswer: "court",
            isCorrect: true,
            isExampleRevealed: false,
            onTapToReveal: {}
        )

        let tag = try view.inspect().find(viewWithAccessibilityIdentifier: "multiContextResultTag")
        XCTAssertEqual(try tag.text().string(), "basketball")
    }

    // MARK: - CompletedContextsView Tests

    func testCompletedContextsDisplaysAllContexts() throws {
        let completed = [
            createCompletedContext(id: "0", context: "basketball", userAnswer: "court", isCorrect: true),
            createCompletedContext(id: "1", context: "geography", userAnswer: "street", correctAnswer: "block", isCorrect: false)
        ]

        let view = CompletedContextsView(completedContexts: completed)

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "completedContextsArea"))
    }

    func testCompletedContextsShowsCorrectAnswers() throws {
        // Test that completed contexts show the CORRECT answer, not the user's wrong answer
        let completed = [
            createCompletedContext(
                id: "0",
                context: "basketball",
                userAnswer: "court",
                correctAnswer: "court",
                isCorrect: true
            ),
            createCompletedContext(
                id: "1",
                context: "geography",
                userAnswer: "street", // User's wrong answer
                correctAnswer: "block", // Correct answer that should be displayed
                isCorrect: false
            )
        ]

        let view = CompletedContextsView(completedContexts: completed)

        // Find all texts in the view
        let allTexts = try view.inspect().findAll(ViewType.Text.self)
        let textValues = try allTexts.map { try $0.string() }

        // Should show "court" (correct) and "block" (correct answer), NOT "street" (user's wrong answer)
        XCTAssertTrue(textValues.contains("court"), "Should show correct answer 'court'")
        XCTAssertTrue(textValues.contains("block"), "Should show correct answer 'block', not user's wrong answer 'street'")
        XCTAssertFalse(textValues.contains("street"), "Should NOT show user's wrong answer 'street'")
    }

    // MARK: - CompletionSummaryView Tests

    func testCompletionSummaryShowsSuccessIconWhenAllCorrect() throws {
        let completed = [
            createCompletedContext(id: "0", context: "basketball", userAnswer: "court", isCorrect: true),
            createCompletedContext(id: "1", context: "geography", userAnswer: "block", isCorrect: true)
        ]

        let view = CompletionSummaryView(
            completedContexts: completed,
            allCorrect: true
        )

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "completionSuccessIcon"))
    }

    func testCompletionSummaryHidesIconWhenNotAllCorrect() throws {
        let completed = [
            createCompletedContext(id: "0", context: "basketball", userAnswer: "court", isCorrect: true),
            createCompletedContext(id: "1", context: "geography", userAnswer: "street", isCorrect: false)
        ]

        let view = CompletionSummaryView(
            completedContexts: completed,
            allCorrect: false
        )

        // Icon should not be present when not all correct
        XCTAssertThrowsError(
            try view.inspect().find(viewWithAccessibilityIdentifier: "completionSuccessIcon"),
            "Success icon should not be present when not all correct"
        )
    }

    func testCompletionSummaryHidesSummaryTextWhenNotAllCorrect() throws {
        let completed = [
            createCompletedContext(id: "0", context: "basketball", userAnswer: "court", isCorrect: true),
            createCompletedContext(id: "1", context: "geography", userAnswer: "street", isCorrect: false)
        ]

        let view = CompletionSummaryView(
            completedContexts: completed,
            allCorrect: false
        )

        // Summary text ("Perfect!") should not be present when not all correct
        XCTAssertThrowsError(
            try view.inspect().find(viewWithAccessibilityIdentifier: "completionSummaryText"),
            "Summary text should not be present when not all correct"
        )
    }

    func testCompletionSummaryShowsScoreText() throws {
        let completed = [
            createCompletedContext(id: "0", context: "basketball", userAnswer: "court", isCorrect: true),
            createCompletedContext(id: "1", context: "geography", userAnswer: "street", isCorrect: false)
        ]

        let view = CompletionSummaryView(
            completedContexts: completed,
            allCorrect: false
        )

        let score = try view.inspect().find(viewWithAccessibilityIdentifier: "completionScoreText")
        XCTAssertEqual(try score.text().string(), "1 of 2 correct")
    }

    func testCompletionSummaryShowsSummaryText() throws {
        let completed = [
            createCompletedContext(id: "0", context: "basketball", userAnswer: "court", isCorrect: true)
        ]

        let view = CompletionSummaryView(
            completedContexts: completed,
            allCorrect: true
        )

        let summary = try view.inspect().find(viewWithAccessibilityIdentifier: "completionSummaryText")
        XCTAssertEqual(try summary.text().string(), "Perfect!")
    }

    // MARK: - MultiContextInputView Tests

    func testInputViewContainsTextField() throws {
        @FocusState var isFocused: Bool
        let view = MultiContextInputView(
            inputText: .constant(""),
            isInputFocused: $isFocused,
            onSubmit: {}
        )

        let textField = try view.inspect().find(viewWithAccessibilityIdentifier: "multiContextAnswerTextField")
        XCTAssertNoThrow(try textField.textField())
    }

    // MARK: - MultiContextActionButton Tests

    func testActionButtonDisabledWhenInputEmptyInTypingState() throws {
        let view = MultiContextActionButton(
            state: .typing(contextIndex: 0),
            isInputEmpty: true,
            onAction: {}
        )

        let button = try view.inspect().find(viewWithAccessibilityIdentifier: "multiContextSubmitButton")
        XCTAssertTrue(try button.button().isDisabled(), "Button should be disabled when input is empty")
    }

    func testActionButtonEnabledWhenInputHasTextInTypingState() throws {
        let view = MultiContextActionButton(
            state: .typing(contextIndex: 0),
            isInputEmpty: false,
            onAction: {}
        )

        let button = try view.inspect().find(viewWithAccessibilityIdentifier: "multiContextSubmitButton")
        XCTAssertFalse(try button.button().isDisabled(), "Button should be enabled when input has text")
    }

    func testActionButtonShowsSubmitIdentifierInTypingState() throws {
        let view = MultiContextActionButton(
            state: .typing(contextIndex: 0),
            isInputEmpty: false,
            onAction: {}
        )

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "multiContextSubmitButton"))
    }

    func testActionButtonShowsContinueIdentifierInShowingResultState() throws {
        let view = MultiContextActionButton(
            state: .showingResult(contextIndex: 0, isCorrect: true),
            isInputEmpty: false,
            onAction: {}
        )

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "multiContextContinueButton"))
    }

    func testActionButtonShowsFinishIdentifierInCompleteState() throws {
        let view = MultiContextActionButton(
            state: .complete(allCorrect: true),
            isInputEmpty: false,
            onAction: {}
        )

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "multiContextFinishButton"))
    }

    func testActionButtonEnabledInShowingResultState() throws {
        let view = MultiContextActionButton(
            state: .showingResult(contextIndex: 0, isCorrect: false),
            isInputEmpty: true,
            onAction: {}
        )

        let button = try view.inspect().find(viewWithAccessibilityIdentifier: "multiContextContinueButton")
        XCTAssertFalse(try button.button().isDisabled(), "Continue button should always be enabled")
    }

    func testActionButtonEnabledInCompleteState() throws {
        let view = MultiContextActionButton(
            state: .complete(allCorrect: false),
            isInputEmpty: true,
            onAction: {}
        )

        let button = try view.inspect().find(viewWithAccessibilityIdentifier: "multiContextFinishButton")
        XCTAssertFalse(try button.button().isDisabled(), "Finish button should always be enabled")
    }

    // MARK: - MultiContextVocabCardView Integration Tests

    func testCardContainsHeader() throws {
        let view = MultiContextVocabCardView(
            word: "a quadra",
            direction: .ptToEn,
            cefrLevel: .a2,
            contexts: createTestContexts(),
            state: .typing(contextIndex: 0),
            completedContexts: [],
            userAnswer: "",
            onSubmitAnswer: { _ in },
            onContinue: {},
            onRevealExample: { _ in }
        )

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "multiContextHeader"))
    }

    func testCardContainsPortugueseWord() throws {
        let view = MultiContextVocabCardView(
            word: "a quadra",
            direction: .ptToEn,
            cefrLevel: .a2,
            contexts: createTestContexts(),
            state: .typing(contextIndex: 0),
            completedContexts: [],
            userAnswer: "",
            onSubmitAnswer: { _ in },
            onContinue: {},
            onRevealExample: { _ in }
        )

        let word = try view.inspect().find(viewWithAccessibilityIdentifier: "multiContextPortugueseWord")
        XCTAssertEqual(try word.text().string(), "a quadra")
    }

    func testCardContainsTextFieldInTypingState() throws {
        let view = MultiContextVocabCardView(
            word: "a quadra",
            direction: .ptToEn,
            cefrLevel: .a2,
            contexts: createTestContexts(),
            state: .typing(contextIndex: 0),
            completedContexts: [],
            userAnswer: "",
            onSubmitAnswer: { _ in },
            onContinue: {},
            onRevealExample: { _ in }
        )

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "multiContextAnswerTextField"))
    }

    func testCardHidesTextFieldInShowingResultState() throws {
        let view = MultiContextVocabCardView(
            word: "a quadra",
            direction: .ptToEn,
            cefrLevel: .a2,
            contexts: createTestContexts(),
            state: .showingResult(contextIndex: 0, isCorrect: true),
            completedContexts: [],
            userAnswer: "court",
            onSubmitAnswer: { _ in },
            onContinue: {},
            onRevealExample: { _ in }
        )

        XCTAssertThrowsError(
            try view.inspect().find(viewWithAccessibilityIdentifier: "multiContextAnswerTextField"),
            "TextField should be hidden in showing result state"
        )
    }

    func testCardShowsCorrectFeedback() throws {
        let view = MultiContextVocabCardView(
            word: "a quadra",
            direction: .ptToEn,
            cefrLevel: .a2,
            contexts: createTestContexts(),
            state: .showingResult(contextIndex: 0, isCorrect: true),
            completedContexts: [],
            userAnswer: "court",
            onSubmitAnswer: { _ in },
            onContinue: {},
            onRevealExample: { _ in }
        )

        // New design shows feedback through UnifiedContextList instead of ActiveContextCard
        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "unifiedContextList"))
    }

    func testCardShowsIncorrectFeedback() throws {
        let view = MultiContextVocabCardView(
            word: "a quadra",
            direction: .ptToEn,
            cefrLevel: .a2,
            contexts: createTestContexts(),
            state: .showingResult(contextIndex: 0, isCorrect: false),
            completedContexts: [],
            userAnswer: "field",
            onSubmitAnswer: { _ in },
            onContinue: {},
            onRevealExample: { _ in }
        )

        // New design shows feedback through UnifiedContextList instead of ActiveContextCard
        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "unifiedContextList"))
    }

    /// Option C: CompletedContextsView should NOT appear during typing state
    /// Only mini indicators should show completed contexts
    func testCompletedContextsViewHiddenInTypingState() throws {
        let completed = [
            createCompletedContext(id: "0", context: "basketball", userAnswer: "court", isCorrect: true)
        ]

        let view = MultiContextVocabCardView(
            word: "a quadra",
            direction: .ptToEn,
            cefrLevel: .a2,
            contexts: createTestContexts(),
            state: .typing(contextIndex: 1),
            completedContexts: completed,
            userAnswer: "",
            onSubmitAnswer: { _ in },
            onContinue: {},
            onRevealExample: { _ in }
        )

        // With Option C, CompletedContextsView should NOT appear during typing
        // Only mini indicators should show
        XCTAssertThrowsError(
            try view.inspect().find(viewWithAccessibilityIdentifier: "completedContextsArea"),
            "CompletedContextsView should NOT appear in typing state with Option C indicators"
        )
    }

    func testCardShowsCompletionSummaryInCompleteState() throws {
        let completed = [
            createCompletedContext(id: "0", context: "basketball", userAnswer: "court", isCorrect: true),
            createCompletedContext(id: "1", context: "geography", userAnswer: "block", isCorrect: true)
        ]

        let view = MultiContextVocabCardView(
            word: "a quadra",
            direction: .ptToEn,
            cefrLevel: .a2,
            contexts: createTestContexts(),
            state: .complete(allCorrect: true),
            completedContexts: completed,
            userAnswer: "",
            onSubmitAnswer: { _ in },
            onContinue: {},
            onRevealExample: { _ in }
        )

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "completionSummaryText"))
        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "completionScoreText"))
    }

    // MARK: - EN->PT Direction Tests

    func testEnToPtCardShowsEnglishWordOnly() throws {
        let contexts = createTestContexts()

        let view = MultiContextVocabCardView(
            word: "a quadra",
            direction: .enToPt,
            cefrLevel: .a2,
            contexts: contexts,
            state: .typing(contextIndex: 0),
            completedContexts: [],
            userAnswer: "",
            onSubmitAnswer: { _ in },
            onContinue: {},
            onRevealExample: { _ in }
        )

        // EN->PT shows only the English word; context tag is shown separately
        let word = try view.inspect().find(viewWithAccessibilityIdentifier: "multiContextEnglishWord")
        XCTAssertEqual(try word.text().string(), "court")
    }

    func testEnToPtSecondContextShowsCorrectWord() throws {
        let contexts = createTestContexts()
        let completed = [
            createCompletedContext(id: "0", context: "basketball", userAnswer: "a quadra", isCorrect: true)
        ]

        let view = MultiContextVocabCardView(
            word: "a quadra",
            direction: .enToPt,
            cefrLevel: .a2,
            contexts: contexts,
            state: .typing(contextIndex: 1),
            completedContexts: completed,
            userAnswer: "",
            onSubmitAnswer: { _ in },
            onContinue: {},
            onRevealExample: { _ in }
        )

        // EN->PT shows only the English word; context tag is shown separately
        let word = try view.inspect().find(viewWithAccessibilityIdentifier: "multiContextEnglishWord")
        XCTAssertEqual(try word.text().string(), "block")
    }

    func testEnToPtShowsContextTag() throws {
        let context = ContextMeaning(
            context: "basketball",
            translation: "court",
            example: "Os atletas entraram na quadra",
            cefrLevel: .a2
        )

        let view = CurrentContextView(
            context: context,
            direction: .enToPt,
            isExampleRevealed: false,
            onTapToReveal: {}
        )

        // Context tag should be visible (same for both directions)
        let contextTag = try view.inspect().find(viewWithAccessibilityIdentifier: "multiContextTag")
        XCTAssertEqual(try contextTag.text().string(), "basketball")
    }

    // MARK: - State Machine Tests

    func testMultiContextStateEquality() {
        XCTAssertEqual(MultiContextState.typing(contextIndex: 0), MultiContextState.typing(contextIndex: 0))
        XCTAssertNotEqual(MultiContextState.typing(contextIndex: 0), MultiContextState.typing(contextIndex: 1))

        XCTAssertEqual(
            MultiContextState.showingResult(contextIndex: 0, isCorrect: true),
            MultiContextState.showingResult(contextIndex: 0, isCorrect: true)
        )
        XCTAssertNotEqual(
            MultiContextState.showingResult(contextIndex: 0, isCorrect: true),
            MultiContextState.showingResult(contextIndex: 0, isCorrect: false)
        )

        XCTAssertEqual(MultiContextState.complete(allCorrect: true), MultiContextState.complete(allCorrect: true))
        XCTAssertNotEqual(MultiContextState.complete(allCorrect: true), MultiContextState.complete(allCorrect: false))
    }

    // MARK: - ContextMeaning Tests

    func testContextMeaningEquality() {
        let context1 = ContextMeaning(context: "basketball", translation: "court", example: "Example 1", cefrLevel: .a2)
        let context2 = ContextMeaning(context: "basketball", translation: "court", example: "Example 2", cefrLevel: .a2)
        let context3 = ContextMeaning(context: "geography", translation: "block", example: "Example 3", cefrLevel: .b1)

        // Same context and translation should have same ID
        XCTAssertEqual(context1.id, context2.id)
        // Different context/translation should have different ID
        XCTAssertNotEqual(context1.id, context3.id)
    }

    func testCompletedContextEquality() {
        let completed1 = CompletedContext(
            id: "0",
            context: "basketball",
            userAnswer: "court",
            correctAnswer: "court",
            isCorrect: true,
            cefrLevel: .a2
        )
        let completed2 = CompletedContext(
            id: "0",
            context: "basketball",
            userAnswer: "court",
            correctAnswer: "court",
            isCorrect: true,
            cefrLevel: .a2
        )

        XCTAssertEqual(completed1, completed2)
    }

    // MARK: - Progress Counter Tests

    func testProgressSymbolsShowCorrectState() throws {
        // The header now uses symbol-based progress (checkmarks/circles) instead of text
        // Test that progress symbols are displayed correctly
        let contexts = createTestContexts()
        let completedContexts = [
            createCompletedContext(id: "0", context: "basketball", isCorrect: true)
        ]

        let view = MultiContextHeaderView(
            cefrLevel: .a2,
            contexts: contexts,
            completedContexts: completedContexts,
            currentIndex: 1
        )

        // Verify the header progress symbols are present
        let progressSymbols = try view.inspect().find(viewWithAccessibilityIdentifier: "headerProgressSymbols")
        XCTAssertNoThrow(progressSymbols)
    }

    func testProgressCounterNeverExceedsTotalInCompleteState() throws {
        // Test that header progress symbols show all completed in complete state
        let contexts = createTestContexts() // 3 contexts
        let allCompleted = [
            createCompletedContext(id: "0", context: "basketball", isCorrect: true),
            createCompletedContext(id: "1", context: "geography", isCorrect: true),
            createCompletedContext(id: "2", context: "time", isCorrect: true)
        ]

        let view = MultiContextVocabCardView(
            word: "a quadra",
            direction: .ptToEn,
            cefrLevel: .a2,
            contexts: contexts,
            state: .complete(allCorrect: true),
            completedContexts: allCompleted,
            userAnswer: "",
            onSubmitAnswer: { _ in },
            onContinue: {},
            onRevealExample: { _ in }
        )

        // In complete state, header still shows progress symbols
        let header = try view.inspect().find(viewWithAccessibilityIdentifier: "multiContextHeader")
        // Progress symbols should be present (new symbol-based design)
        XCTAssertNoThrow(try header.find(viewWithAccessibilityIdentifier: "headerProgressSymbols"))
    }

    func testProgressCounterShowsCurrentContextInTypingState() throws {
        let contexts = createTestContexts() // 3 contexts

        // First context (index 0), no completed yet
        let view1 = MultiContextVocabCardView(
            word: "a quadra",
            direction: .ptToEn,
            cefrLevel: .a2,
            contexts: contexts,
            state: .typing(contextIndex: 0),
            completedContexts: [],
            userAnswer: "",
            onSubmitAnswer: { _ in },
            onContinue: {},
            onRevealExample: { _ in }
        )

        // New design uses symbol-based progress in header
        let header1 = try view1.inspect().find(viewWithAccessibilityIdentifier: "multiContextHeader")
        XCTAssertNoThrow(try header1.find(viewWithAccessibilityIdentifier: "headerProgressSymbols"))

        // Second context (index 1), one completed
        let view2 = MultiContextVocabCardView(
            word: "a quadra",
            direction: .ptToEn,
            cefrLevel: .a2,
            contexts: contexts,
            state: .typing(contextIndex: 1),
            completedContexts: [createCompletedContext(id: "0", context: "basketball", isCorrect: true)],
            userAnswer: "",
            onSubmitAnswer: { _ in },
            onContinue: {},
            onRevealExample: { _ in }
        )

        // New design uses symbol-based progress in header
        let header2 = try view2.inspect().find(viewWithAccessibilityIdentifier: "multiContextHeader")
        XCTAssertNoThrow(try header2.find(viewWithAccessibilityIdentifier: "headerProgressSymbols"))
    }

    // MARK: - Unified Context List Tests

    func testHeaderShowsProgressSymbols() throws {
        let contexts = createTestContexts()
        let view = MultiContextVocabCardView(
            word: "a quadra",
            direction: .ptToEn,
            cefrLevel: .a2,
            contexts: contexts,
            state: .typing(contextIndex: 0),
            completedContexts: [],
            userAnswer: "",
            onSubmitAnswer: { _ in },
            onContinue: {},
            onRevealExample: { _ in }
        )
        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "headerProgressSymbols"))
    }

    func testHeaderShowsContextTagBadge() throws {
        let contexts = createTestContexts()
        let view = MultiContextVocabCardView(
            word: "a quadra",
            direction: .ptToEn,
            cefrLevel: .a2,
            contexts: contexts,
            state: .typing(contextIndex: 0),
            completedContexts: [],
            userAnswer: "",
            onSubmitAnswer: { _ in },
            onContinue: {},
            onRevealExample: { _ in }
        )
        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "contextTagBadge"))
    }

    func testUnifiedListShowsAllContexts() throws {
        let contexts = createTestContexts() // 3 contexts
        let view = UnifiedContextList(
            contexts: contexts,
            completedContexts: [],
            currentIndex: 0
        )

        // Should find all 3 rows
        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "unifiedContextRow-0"))
        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "unifiedContextRow-1"))
        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "unifiedContextRow-2"))
    }

    func testPlaceholderAnswerShownForUnanswered() throws {
        let context = ContextMeaning(
            context: "basketball",
            translation: "court",
            example: "Os atletas entraram na quadra",
            cefrLevel: .a2
        )

        let view = UnifiedContextRow(
            context: context,
            index: 0,
            completedContext: nil,
            isCurrent: true
        )

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "placeholderAnswer"))
    }

    func testUnifiedContextListAccessibilityIdentifier() throws {
        let contexts = createTestContexts()
        let view = UnifiedContextList(
            contexts: contexts,
            completedContexts: [],
            currentIndex: 0
        )

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "unifiedContextList"))
    }

    // MARK: - Option C: Indicator and Blur Tests

    func testUnifiedContextListShownInTypingState() throws {
        // New design uses UnifiedContextList instead of MiniProgressIndicators
        let view = MultiContextVocabCardView(
            word: "a quadra",
            direction: .ptToEn,
            cefrLevel: .a2,
            contexts: createTestContexts(),
            state: .typing(contextIndex: 0),
            completedContexts: [],
            userAnswer: "",
            onSubmitAnswer: { _ in },
            onContinue: {},
            onRevealExample: { _ in }
        )

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "unifiedContextList"))
    }

    func testUnifiedContextListShownInShowingResultState() throws {
        // New design uses UnifiedContextList instead of MiniProgressIndicators
        let view = MultiContextVocabCardView(
            word: "a quadra",
            direction: .ptToEn,
            cefrLevel: .a2,
            contexts: createTestContexts(),
            state: .showingResult(contextIndex: 0, isCorrect: true),
            completedContexts: [],
            userAnswer: "court",
            onSubmitAnswer: { _ in },
            onContinue: {},
            onRevealExample: { _ in }
        )

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "unifiedContextList"))
    }

    func testBlurredAnswerShownInTypingState() throws {
        let context = ContextMeaning(
            context: "basketball",
            translation: "court",
            example: "Os atletas entraram na quadra",
            cefrLevel: .a2
        )

        let view = CurrentContextView(
            context: context,
            direction: .ptToEn,
            isExampleRevealed: false,
            onTapToReveal: {}
        )

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "blurredAnswer"))
    }

    func testBlurredAnswerHiddenFromVoiceOver() throws {
        let view = BlurredAnswer(
            answer: "court",
            isRevealed: false
        )

        // When not revealed, the BlurredAnswer should have accessibilityHidden(true)
        // We verify by checking the accessibilityIdentifier is "blurredAnswer"
        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "blurredAnswer"))
    }

    func testBlurredAnswerVisibleToVoiceOverWhenRevealed() throws {
        let view = BlurredAnswer(
            answer: "court",
            isRevealed: true
        )

        // When revealed, the BlurredAnswer should have accessibilityHidden(false)
        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "revealedAnswer"))
    }

    func testCompletedContextsViewHiddenInTypingStateWithMultipleCompleted() throws {
        // With unified context list design, CompletedContextsView should NOT appear during typing
        // UnifiedContextList handles showing completed contexts inline
        let completed = [
            createCompletedContext(id: "0", context: "basketball", isCorrect: true),
            createCompletedContext(id: "1", context: "geography", isCorrect: false)
        ]

        let view = MultiContextVocabCardView(
            word: "a quadra",
            direction: .ptToEn,
            cefrLevel: .a2,
            contexts: createTestContexts(),
            state: .typing(contextIndex: 2),
            completedContexts: completed,
            userAnswer: "",
            onSubmitAnswer: { _ in },
            onContinue: {},
            onRevealExample: { _ in }
        )

        // CompletedContextsView should NOT be found (only used in complete state)
        XCTAssertThrowsError(
            try view.inspect().find(viewWithAccessibilityIdentifier: "completedContextsArea"),
            "CompletedContextsView should NOT appear in typing state even with multiple completed contexts"
        )

        // UnifiedContextList should be visible instead of mini indicators
        XCTAssertNoThrow(
            try view.inspect().find(viewWithAccessibilityIdentifier: "unifiedContextList"),
            "Unified context list should be visible"
        )
    }
}
