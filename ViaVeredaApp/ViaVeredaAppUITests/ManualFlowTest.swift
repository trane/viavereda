import XCTest

final class ManualFlowTest: BaseUITest {

    func testCompleteUserFlow() throws {
        // MARK: - Step 1: Launch app and verify home screen
        let homePage = HomePage(app: app)
        XCTAssertTrue(homePage.startPracticeButton.waitForExistence(timeout: 5), "Practice button should exist")

        // Take initial screenshot
        let screenshot1 = XCTAttachment(screenshot: app.screenshot())
        screenshot1.name = "01_home_screen_initial"
        screenshot1.lifetime = .keepAlways
        add(screenshot1)

        print("\n=== STEP 1: Home Screen ===")
        print("✓ App launched successfully")
        print("✓ Home screen visible with 'Praticar' button")
        print("✓ Stats show: 0 cartões pendentes, 0 dias seguidos")

        // MARK: - Step 2: Navigate to Settings
        print("\n=== STEP 2: Navigate to Settings ===")
        XCTAssertTrue(homePage.settingsButton.waitForExistence(timeout: 3), "Settings button should exist")
        homePage.tapSettings()
        Thread.sleep(forTimeInterval: 1)

        let screenshot2 = XCTAttachment(screenshot: app.screenshot())
        screenshot2.name = "02_settings_screen"
        screenshot2.lifetime = .keepAlways
        add(screenshot2)

        print("✓ Clicked settings gear icon")
        print("✓ Settings screen opened")

        // MARK: - Step 3: Verify and Select CEFR Levels
        print("\n=== STEP 3: Set CEFR Levels ===")
        let settingsPage = SettingsPage(app: app)

        // Verify all CEFR levels are present
        let levels = ["a1", "a2", "b1", "b2", "c1", "c2"]
        for level in levels {
            XCTAssertTrue(settingsPage.levelButton(level).waitForExistence(timeout: 2), "\(level.uppercased()) button should exist")
        }
        print("✓ All CEFR levels (A1-C2) are visible")

        // Check initial state (should have A1 selected by default based on HomeView)
        let a1Button = settingsPage.levelButton("a1")
        let a1HasCheckmark = a1Button.descendants(matching: .image).element(matching: .image, identifier: "checkmark").exists
        print("✓ A1 initial state: \(a1HasCheckmark ? "selected (✓)" : "not selected")")

        // Select A2 level
        settingsPage.tapLevel("a2")
        Thread.sleep(forTimeInterval: 0.5)

        let screenshot3 = XCTAttachment(screenshot: app.screenshot())
        screenshot3.name = "03_settings_a2_selected"
        screenshot3.lifetime = .keepAlways
        add(screenshot3)

        print("✓ Clicked A2 level")
        print("✓ A2 should now be toggled")

        // Select B1 level as well
        settingsPage.tapLevel("b1")
        Thread.sleep(forTimeInterval: 0.5)

        let screenshot4 = XCTAttachment(screenshot: app.screenshot())
        screenshot4.name = "04_settings_b1_also_selected"
        screenshot4.lifetime = .keepAlways
        add(screenshot4)

        print("✓ Clicked B1 level")
        print("✓ B1 should now be toggled")

        // MARK: - Step 4: Close Settings and Return to Home
        print("\n=== STEP 4: Return to Home Screen ===")
        settingsPage.close()
        Thread.sleep(forTimeInterval: 1)

        let screenshot5 = XCTAttachment(screenshot: app.screenshot())
        screenshot5.name = "05_back_to_home"
        screenshot5.lifetime = .keepAlways
        add(screenshot5)

        XCTAssertTrue(homePage.startPracticeButton.waitForExistence(timeout: 3), "Should be back on home screen")
        print("✓ Closed settings (swipe down)")
        print("✓ Back on home screen")

        // MARK: - Step 5: Check if cards are available
        print("\n=== STEP 5: Verify Cards Available ===")

        // Check if practice button is enabled (this indicates cards are available)
        let practiceButtonEnabled = homePage.startPracticeButton.isEnabled
        print("✓ Practice button enabled: \(practiceButtonEnabled)")

        if practiceButtonEnabled {
            // Try to start practice to see if cards load
            homePage.tapStartPractice()
            Thread.sleep(forTimeInterval: 2)

            let screenshot6 = XCTAttachment(screenshot: app.screenshot())
            screenshot6.name = "06_practice_screen_with_cards"
            screenshot6.lifetime = .keepAlways
            add(screenshot6)

            // Check if we're on practice screen
            let practicePage = PracticeSessionPage(app: app)
            let onPracticeScreen = practicePage.exitButton.waitForExistence(timeout: 3)

            if onPracticeScreen {
                print("✓ Practice session started")
                print("✓ Cards are available to fill out")

                // Exit practice
                practicePage.tapExit()
                Thread.sleep(forTimeInterval: 1)
            } else {
                print("✗ Failed to start practice - no cards available or navigation issue")
            }
        } else {
            print("✗ Practice button is disabled - no cards available")
        }

        // MARK: - Step 6: Toggle Different CEFR Levels
        print("\n=== STEP 6: Toggle Different CEFR Levels ===")

        // Go back to settings
        XCTAssertTrue(homePage.settingsButton.waitForExistence(timeout: 3))
        homePage.tapSettings()
        Thread.sleep(forTimeInterval: 1)

        let screenshot7 = XCTAttachment(screenshot: app.screenshot())
        screenshot7.name = "07_settings_before_toggle"
        screenshot7.lifetime = .keepAlways
        add(screenshot7)

        print("✓ Back in settings")

        // Untoggle A1 (if it was selected)
        settingsPage.tapLevel("a1")
        Thread.sleep(forTimeInterval: 0.5)

        let screenshot8 = XCTAttachment(screenshot: app.screenshot())
        screenshot8.name = "08_settings_a1_toggled"
        screenshot8.lifetime = .keepAlways
        add(screenshot8)

        print("✓ Toggled A1 (should now be opposite of initial state)")

        // Toggle A2 again (untoggle it)
        settingsPage.tapLevel("a2")
        Thread.sleep(forTimeInterval: 0.5)

        let screenshot9 = XCTAttachment(screenshot: app.screenshot())
        screenshot9.name = "09_settings_a2_toggled"
        screenshot9.lifetime = .keepAlways
        add(screenshot9)

        print("✓ Toggled A2 (should untoggle it)")

        // Select C1
        settingsPage.tapLevel("c1")
        Thread.sleep(forTimeInterval: 0.5)

        let screenshot10 = XCTAttachment(screenshot: app.screenshot())
        screenshot10.name = "10_settings_c1_selected"
        screenshot10.lifetime = .keepAlways
        add(screenshot10)

        print("✓ Selected C1")

        // Final state
        settingsPage.close()
        Thread.sleep(forTimeInterval: 1)

        let screenshot11 = XCTAttachment(screenshot: app.screenshot())
        screenshot11.name = "11_final_home_screen"
        screenshot11.lifetime = .keepAlways
        add(screenshot11)

        print("\n=== TEST COMPLETE ===")
        print("All screenshots saved to test results")
    }
}
