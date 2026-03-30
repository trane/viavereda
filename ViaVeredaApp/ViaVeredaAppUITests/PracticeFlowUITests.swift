import XCTest

final class PracticeFlowUITests: BaseUITest {
    var homePage: HomePage!
    var practiceSession: PracticeSessionPage!

    override func setUpWithError() throws {
        try super.setUpWithError()
        homePage = HomePage(app: app)
        practiceSession = PracticeSessionPage(app: app)

        // Navigate to practice session
        XCTAssertTrue(homePage.startPracticeButton.waitForExistence(timeout: 5))
        homePage.tapStartPractice()
        Thread.sleep(forTimeInterval: 2)
    }

    func testPracticeSessionStartsAndShowsProgressBar() throws {
        // Then: Practice session view appears with progress bar
        XCTAssertTrue(practiceSession.progressBar.waitForExistence(timeout: 3))
        XCTAssertTrue(practiceSession.exitButton.exists)
    }

    func testAnswerMultipleChoiceQuestion() throws {
        // Given: Practice session is showing
        XCTAssertTrue(practiceSession.progressBar.waitForExistence(timeout: 3))

        // When: Find any multiple choice button and tap it
        let multipleChoiceButtons = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'multipleChoiceOption_'"))

        if multipleChoiceButtons.count > 0 {
            let firstButton = multipleChoiceButtons.element(boundBy: 0)
            XCTAssertTrue(firstButton.exists, "No multiple choice options found")
            firstButton.tap()

            // Then: Result view should appear with continue button
            XCTAssertTrue(practiceSession.continueButton.waitForExistence(timeout: 3))
        }
    }

    func testContinueToNextCardAfterAnswer() throws {
        // Given: Practice session is showing
        XCTAssertTrue(practiceSession.progressBar.waitForExistence(timeout: 3))

        // When: Answer a question
        let multipleChoiceButtons = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'multipleChoiceOption_'"))
        if multipleChoiceButtons.count > 0 {
            multipleChoiceButtons.element(boundBy: 0).tap()
            Thread.sleep(forTimeInterval: 1)

            // And: Tap continue
            XCTAssertTrue(practiceSession.continueButton.waitForExistence(timeout: 3))
            practiceSession.tapContinue()
            Thread.sleep(forTimeInterval: 1)

            // Then: Either next card appears or session is complete
            let hasMoreCards = multipleChoiceButtons.count > 0 || practiceSession.finishSessionButton.exists
            XCTAssertTrue(hasMoreCards, "No next card or finish button found")
        }
    }

    func testCompleteFullPracticeSession() throws {
        // Given: Practice session is showing
        XCTAssertTrue(practiceSession.progressBar.waitForExistence(timeout: 3))

        // When: Answer all cards (max 10 to avoid infinite loop)
        for _ in 0..<10 {
            // Check if session is complete
            if practiceSession.finishSessionButton.exists {
                break
            }

            // Answer the current card
            let multipleChoiceButtons = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'multipleChoiceOption_'"))
            if multipleChoiceButtons.count > 0 {
                multipleChoiceButtons.element(boundBy: 0).tap()
                Thread.sleep(forTimeInterval: 1)

                // Tap continue if it appears
                if practiceSession.continueButton.waitForExistence(timeout: 2) {
                    practiceSession.tapContinue()
                    Thread.sleep(forTimeInterval: 1)
                }
            } else {
                break
            }
        }

        // Then: Session complete screen should appear
        XCTAssertTrue(practiceSession.finishSessionButton.waitForExistence(timeout: 3))
    }

    func testFinishSessionReturnsToHome() throws {
        // Given: Complete a practice session
        XCTAssertTrue(practiceSession.progressBar.waitForExistence(timeout: 3))

        // Answer cards until session complete
        for _ in 0..<10 {
            if practiceSession.finishSessionButton.exists {
                break
            }

            let multipleChoiceButtons = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'multipleChoiceOption_'"))
            if multipleChoiceButtons.count > 0 {
                multipleChoiceButtons.element(boundBy: 0).tap()
                Thread.sleep(forTimeInterval: 1)

                if practiceSession.continueButton.waitForExistence(timeout: 2) {
                    practiceSession.tapContinue()
                    Thread.sleep(forTimeInterval: 1)
                }
            } else {
                break
            }
        }

        // When: Tap finish button
        XCTAssertTrue(practiceSession.finishSessionButton.waitForExistence(timeout: 3))
        practiceSession.tapFinish()
        Thread.sleep(forTimeInterval: 1)

        // Then: Should return to home screen
        XCTAssertTrue(homePage.startPracticeButton.waitForExistence(timeout: 3))
    }

    func testExitPracticeSessionMidway() throws {
        // Given: Practice session is showing
        XCTAssertTrue(practiceSession.progressBar.waitForExistence(timeout: 3))
        XCTAssertTrue(practiceSession.exitButton.exists)

        // When: Tap exit button
        practiceSession.tapExit()
        Thread.sleep(forTimeInterval: 1)

        // Then: Should return to home screen
        XCTAssertTrue(homePage.startPracticeButton.waitForExistence(timeout: 3))
    }
}
