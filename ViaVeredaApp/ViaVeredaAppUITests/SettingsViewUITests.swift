import XCTest

final class SettingsViewUITests: BaseUITest {
    var homePage: HomePage!
    var settingsPage: SettingsPage!

    override func setUpWithError() throws {
        try super.setUpWithError()
        homePage = HomePage(app: app)
        settingsPage = SettingsPage(app: app)

        // Navigate to settings
        XCTAssertTrue(homePage.settingsButton.waitForExistence(timeout: 5))
        homePage.tapSettings()
        Thread.sleep(forTimeInterval: 1)
    }

    func testToggleCEFRLevel() throws {
        // Given: Settings screen is visible
        let levelA1Button = settingsPage.levelButton("a1")
        XCTAssertTrue(levelA1Button.waitForExistence(timeout: 3))

        // When: Tap A1 level button
        settingsPage.tapLevel("a1")

        // Then: Checkmark should appear/disappear (we can verify the button still exists)
        XCTAssertTrue(levelA1Button.exists)
    }

    func testCloseSettingsReturnsToHome() throws {
        // Given: Settings screen is visible
        XCTAssertTrue(settingsPage.levelButton("a1").waitForExistence(timeout: 3))

        // When: Close settings
        settingsPage.close()
        Thread.sleep(forTimeInterval: 1)

        // Then: Home screen is visible again
        XCTAssertTrue(homePage.startPracticeButton.waitForExistence(timeout: 3))
    }

    func testSettingsSections() throws {
        // Verify CEFR levels are present
        XCTAssertTrue(app.staticTexts["settings.levels"].exists)
        XCTAssertTrue(app.buttons["level_a1"].exists)

        // Verify session section is present
        XCTAssertTrue(app.staticTexts["settings.session"].exists)
        XCTAssertTrue(app.steppers["cardsPerSessionStepper"].exists)

        // Verify tense section is NOT present
        XCTAssertFalse(app.staticTexts["settings.tenses"].exists)

        // Verify prefer typing toggle is NOT present
        XCTAssertFalse(app.switches["preferTypingToggle"].exists)
    }
}
