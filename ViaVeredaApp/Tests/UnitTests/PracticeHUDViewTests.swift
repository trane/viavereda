import XCTest
import SwiftUI
import ViewInspector
@testable import ViaVeredaCore
@testable import ViaVeredaApp
import ViaVeredaUI

/// ViewInspector tests for PracticeHUDView and its sub-components
///
/// Based on the spec in docs/plans/2026-01-12-unify-practice-views-ui-redo.md
///
/// **Testing Strategy:**
/// - PracticeHUDHeaderView renders verb, person, tense correctly
/// - PracticeSentenceView shows blank in typing state
/// - PracticeSentenceView shows green correct answer when correct
/// - PracticeSentenceView shows strikethrough + correct when incorrect
/// - Translation toggle works correctly
/// - Button disabled when input empty
/// - Button enabled when input has text
final class PracticeHUDViewTests: XCTestCase {

    // MARK: - Test Data

    private func createMockCard(
        sceneSetting: String? = nil,
        translationNatural: String? = "I speak Portuguese every day."
    ) -> ConjugationCard {
        ConjugationCard(
            id: "test-card-1",
            verbId: "falar",
            infinitive: "falar",
            tense: .presente,
            cefrLevel: .a1,
            isIrregular: false,
            isReflexive: false,
            sentenceTemplate: "____ português todos os dias.",
            conjugations: [
                .eu: "falo",
                .voce_ele_ela: "fala",
                .nos: "falamos",
                .voces_eles_elas: "falam"
            ],
            sceneSetting: sceneSetting,
            translationNatural: translationNatural
        )
    }

    // MARK: - PracticeHUDHeaderView Tests

    func testHeaderRendersInfinitive() throws {
        let view = PracticeHUDHeaderView(
            infinitive: "falar",
            person: .eu,
            tense: .presente,
            onTenseTap: {}
        )

        let texts = try view.inspect().findAll(ViewType.Text.self)
        let textStrings = try texts.map { try $0.string() }
        XCTAssertTrue(textStrings.contains("falar"), "Header should display the infinitive")
    }

    func testHeaderRendersPersonDisplayName() throws {
        let view = PracticeHUDHeaderView(
            infinitive: "falar",
            person: .eu,
            tense: .presente,
            onTenseTap: {}
        )

        let texts = try view.inspect().findAll(ViewType.Text.self)
        let textStrings = try texts.map { try $0.string() }
        XCTAssertTrue(textStrings.contains("1a singular"), "Header should display person as '1a singular' for .eu")
    }

    func testHeaderRendersTense() throws {
        let view = PracticeHUDHeaderView(
            infinitive: "falar",
            person: .eu,
            tense: .presente,
            onTenseTap: {}
        )

        let texts = try view.inspect().findAll(ViewType.Text.self)
        let textStrings = try texts.map { try $0.string() }
        XCTAssertTrue(textStrings.contains("Presente"), "Header should display the tense name")
    }

    func testHeaderTenseButtonIsTappable() throws {
        let view = PracticeHUDHeaderView(
            infinitive: "falar",
            person: .eu,
            tense: .presente,
            onTenseTap: {}
        )

        let tenseButton = try view.inspect().find(viewWithAccessibilityIdentifier: "tenseButton")
        XCTAssertNoThrow(try tenseButton.button(), "Tense should be wrapped in a tappable button")
    }

    func testHeaderHasAccessibilityIdentifier() throws {
        let view = PracticeHUDHeaderView(
            infinitive: "falar",
            person: .eu,
            tense: .presente,
            onTenseTap: {}
        )

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "hudHeader"))
    }

    // MARK: - PracticeSceneSettingView Tests

    func testSceneSettingDisplaysText() throws {
        let view = PracticeSceneSettingView(sceneSetting: "Praticando no dia a dia")

        let text = try view.inspect().find(viewWithAccessibilityIdentifier: "sceneSettingText")
        XCTAssertEqual(try text.text().string(), "\"Praticando no dia a dia\"")
    }

    // MARK: - PracticeSentenceView Tests

    func testSentenceShowsBlankInTypingState() throws {
        let view = PracticeSentenceView(
            sentenceTemplate: "____ português todos os dias.",
            subjectVariant: "eu",
            translationNatural: "I speak Portuguese every day.",
            hudState: .typing,
            userAnswer: "",
            correctAnswer: "falo",
            isShowingTranslation: false,
            onTap: {}
        )

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "sentenceTyping"))
    }

    func testSentenceShowsCorrectAnswerWhenCorrect() throws {
        let view = PracticeSentenceView(
            sentenceTemplate: "____ português todos os dias.",
            subjectVariant: "eu",
            translationNatural: "I speak Portuguese every day.",
            hudState: .verified(isCorrect: true),
            userAnswer: "falo",
            correctAnswer: "falo",
            isShowingTranslation: false,
            onTap: {}
        )

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "sentenceCorrect"))
    }

    func testSentenceShowsIncorrectStateWhenWrong() throws {
        let view = PracticeSentenceView(
            sentenceTemplate: "____ português todos os dias.",
            subjectVariant: "eu",
            translationNatural: "I speak Portuguese every day.",
            hudState: .verified(isCorrect: false),
            userAnswer: "falar",
            correctAnswer: "falo",
            isShowingTranslation: false,
            onTap: {}
        )

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "sentenceIncorrect"))
    }

    func testSentenceShowsTranslationWhenToggled() throws {
        let view = PracticeSentenceView(
            sentenceTemplate: "____ português todos os dias.",
            subjectVariant: "eu",
            translationNatural: "I speak Portuguese every day.",
            hudState: .typing,
            userAnswer: "",
            correctAnswer: "falo",
            isShowingTranslation: true,
            onTap: {}
        )

        let translationText = try view.inspect().find(viewWithAccessibilityIdentifier: "translationText")
        XCTAssertEqual(try translationText.text().string(), "I speak Portuguese every day.")
    }

    func testSentenceButtonIsTappable() throws {
        let view = PracticeSentenceView(
            sentenceTemplate: "____ português todos os dias.",
            subjectVariant: "eu",
            translationNatural: "I speak Portuguese every day.",
            hudState: .typing,
            userAnswer: "",
            correctAnswer: "falo",
            isShowingTranslation: false,
            onTap: {}
        )

        let sentenceButton = try view.inspect().find(viewWithAccessibilityIdentifier: "sentenceButton")
        XCTAssertNoThrow(try sentenceButton.button())
    }

    // MARK: - PracticeInputView Tests

    func testInputViewContainsTextField() throws {
        @FocusState var isFocused: Bool
        let view = PracticeInputView(
            inputText: .constant(""),
            isInputFocused: $isFocused,
            onSubmit: {}
        )

        let textField = try view.inspect().find(viewWithAccessibilityIdentifier: "answerTextField")
        XCTAssertNoThrow(try textField.textField())
    }

    // MARK: - PracticeActionButton Tests

    func testActionButtonDisabledWhenInputEmpty() throws {
        let view = PracticeActionButton(
            hudState: .typing,
            isInputEmpty: true,
            onAction: {}
        )

        let button = try view.inspect().find(viewWithAccessibilityIdentifier: "submitAnswerButton")
        XCTAssertTrue(try button.button().isDisabled(), "Button should be disabled when input is empty")
    }

    func testActionButtonEnabledWhenInputHasText() throws {
        let view = PracticeActionButton(
            hudState: .typing,
            isInputEmpty: false,
            onAction: {}
        )

        let button = try view.inspect().find(viewWithAccessibilityIdentifier: "submitAnswerButton")
        XCTAssertFalse(try button.button().isDisabled(), "Button should be enabled when input has text")
    }

    func testActionButtonShowsVerificarInTypingState() throws {
        let view = PracticeActionButton(
            hudState: .typing,
            isInputEmpty: false,
            onAction: {}
        )

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "submitAnswerButton"))
    }

    func testActionButtonShowsContinuarInVerifiedState() throws {
        let view = PracticeActionButton(
            hudState: .verified(isCorrect: true),
            isInputEmpty: false,
            onAction: {}
        )

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "continueButton"))
    }

    func testActionButtonAlwaysEnabledInVerifiedState() throws {
        let view = PracticeActionButton(
            hudState: .verified(isCorrect: false),
            isInputEmpty: true, // Input empty but should still be enabled
            onAction: {}
        )

        let button = try view.inspect().find(viewWithAccessibilityIdentifier: "continueButton")
        XCTAssertFalse(try button.button().isDisabled(), "Continue button should always be enabled")
    }

    // MARK: - PracticeHUDView Integration Tests

    func testHUDContainsHeader() throws {
        let card = createMockCard()
        let view = PracticeHUDView(
            card: card,
            person: .eu,
            subjectVariant: "eu",
            hudState: .typing,
            userAnswer: "",
            onSubmitAnswer: { _ in },
            onContinue: {}
        )

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "hudHeader"))
    }

    func testHUDContainsSentenceButton() throws {
        let card = createMockCard()
        let view = PracticeHUDView(
            card: card,
            person: .eu,
            subjectVariant: "eu",
            hudState: .typing,
            userAnswer: "",
            onSubmitAnswer: { _ in },
            onContinue: {}
        )

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "sentenceButton"))
    }

    func testHUDContainsTextFieldInTypingState() throws {
        let card = createMockCard()
        let view = PracticeHUDView(
            card: card,
            person: .eu,
            subjectVariant: "eu",
            hudState: .typing,
            userAnswer: "",
            onSubmitAnswer: { _ in },
            onContinue: {}
        )

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "answerTextField"))
    }

    func testHUDHidesTextFieldInVerifiedState() throws {
        let card = createMockCard()
        let view = PracticeHUDView(
            card: card,
            person: .eu,
            subjectVariant: "eu",
            hudState: .verified(isCorrect: true),
            userAnswer: "falo",
            onSubmitAnswer: { _ in },
            onContinue: {}
        )

        XCTAssertThrowsError(
            try view.inspect().find(viewWithAccessibilityIdentifier: "answerTextField"),
            "TextField should be hidden in verified state"
        )
    }

    func testHUDShowsReportButtonInVerifiedState() throws {
        let card = createMockCard()
        let view = PracticeHUDView(
            card: card,
            person: .eu,
            subjectVariant: "eu",
            hudState: .verified(isCorrect: true),
            userAnswer: "falo",
            onSubmitAnswer: { _ in },
            onContinue: {}
        )

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "reportProblemButton"))
    }

    func testHUDHidesReportButtonInTypingState() throws {
        let card = createMockCard()
        let view = PracticeHUDView(
            card: card,
            person: .eu,
            subjectVariant: "eu",
            hudState: .typing,
            userAnswer: "",
            onSubmitAnswer: { _ in },
            onContinue: {}
        )

        XCTAssertThrowsError(
            try view.inspect().find(viewWithAccessibilityIdentifier: "reportProblemButton"),
            "Report button should be hidden in typing state"
        )
    }

    func testHUDShowsSceneSettingWhenProvided() throws {
        let card = createMockCard(sceneSetting: "Praticando no dia a dia")
        let view = PracticeHUDView(
            card: card,
            person: .eu,
            subjectVariant: "eu",
            hudState: .typing,
            userAnswer: "",
            onSubmitAnswer: { _ in },
            onContinue: {}
        )

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "sceneSettingText"))
    }

    func testHUDHidesSceneSettingWhenNil() throws {
        let card = createMockCard(sceneSetting: nil)
        let view = PracticeHUDView(
            card: card,
            person: .eu,
            subjectVariant: "eu",
            hudState: .typing,
            userAnswer: "",
            onSubmitAnswer: { _ in },
            onContinue: {}
        )

        XCTAssertThrowsError(
            try view.inspect().find(viewWithAccessibilityIdentifier: "sceneSettingText"),
            "Scene setting should be hidden when nil"
        )
    }
}
