import XCTest

final class HomeViewUITests: BaseUITest {
    var homePage: HomePage!

    override func setUpWithError() throws {
        try super.setUpWithError()
        homePage = HomePage(app: app)
    }

    func testAppLaunchesAndShowsHomeScreen() throws {
        // Verify home screen elements are visible
        XCTAssertTrue(homePage.startPracticeButton.waitForExistence(timeout: 5))
        XCTAssertTrue(homePage.settingsButton.exists)
    }

    func testTapSettingsOpensSettingsSheet() throws {
        // Given: Home screen is visible
        XCTAssertTrue(homePage.settingsButton.waitForExistence(timeout: 5))

        // When: Tap settings button
        homePage.tapSettings()

        // Then: Settings view appears
        let settingsTitle = app.navigationBars["settings.title"]
        XCTAssertTrue(settingsTitle.waitForExistence(timeout: 2))
    }

    func testTapStartPracticeNavigatesToPracticeSession() throws {
        // Given: Home screen is visible
        XCTAssertTrue(homePage.startPracticeButton.waitForExistence(timeout: 5))

        // When: Tap start practice
        homePage.tapStartPractice()

        // Then: Practice session view appears
        let practiceSession = PracticeSessionPage(app: app)
        XCTAssertTrue(practiceSession.progressBar.waitForExistence(timeout: 3))
    }
}
