import XCTest

// MARK: - Home Page
class HomePage {
    let app: XCUIApplication

    init(app: XCUIApplication) {
        self.app = app
    }

    var startPracticeButton: XCUIElement {
        app.buttons["startPracticeButton"]
    }

    var settingsButton: XCUIElement {
        app.buttons["settingsButton"]
    }

    var dueCountText: XCUIElement {
        app.staticTexts["cards.due"]
    }

    var streakCountText: XCUIElement {
        app.staticTexts["streak.days"]
    }

    func tapStartPractice() {
        startPracticeButton.tap()
    }

    func tapSettings() {
        settingsButton.tap()
    }
}

// MARK: - Settings Page
class SettingsPage {
    let app: XCUIApplication

    init(app: XCUIApplication) {
        self.app = app
    }

    func levelButton(_ level: String) -> XCUIElement {
        app.buttons["level_\(level)"]
    }

    func tenseButton(_ tense: String) -> XCUIElement {
        app.buttons["tense_\(tense)"]
    }

    var preferTypingToggle: XCUIElement {
        app.switches["preferTypingToggle"]
    }

    func tapLevel(_ level: String) {
        levelButton(level).tap()
    }

    func tapTense(_ tense: String) {
        tenseButton(tense).tap()
    }

    func togglePreferTyping() {
        preferTypingToggle.tap()
    }

    func close() {
        // Dismiss sheet - try swiping down from the middle of screen
        let normalizedCoordinate = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
        let normalizedEndCoordinate = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.9))
        normalizedCoordinate.press(forDuration: 0.1, thenDragTo: normalizedEndCoordinate)
    }
}

// MARK: - Practice Session Page
class PracticeSessionPage {
    let app: XCUIApplication

    init(app: XCUIApplication) {
        self.app = app
    }

    var progressBar: XCUIElement {
        app.progressIndicators["practiceProgress"]
    }

    var exitButton: XCUIElement {
        app.buttons["exitPracticeButton"]
    }

    var continueButton: XCUIElement {
        app.buttons["continueButton"]
    }

    var finishSessionButton: XCUIElement {
        app.buttons["finishSessionButton"]
    }

    func multipleChoiceOption(_ answer: String) -> XCUIElement {
        app.buttons["multipleChoiceOption_\(answer)"]
    }

    var answerTextField: XCUIElement {
        app.textFields["answerTextField"]
    }

    var submitAnswerButton: XCUIElement {
        app.buttons["submitAnswerButton"]
    }

    func selectMultipleChoiceAnswer(_ answer: String) {
        multipleChoiceOption(answer).tap()
    }

    func typeAnswer(_ answer: String) {
        answerTextField.tap()
        answerTextField.typeText(answer)
        submitAnswerButton.tap()
    }

    func tapContinue() {
        continueButton.tap()
    }

    func tapFinish() {
        finishSessionButton.tap()
    }

    func tapExit() {
        exitButton.tap()
    }
}
