import XCTest

class BaseUITest: XCTestCase {
    var app: XCUIApplication!

    override func setUpWithError() throws {
        try super.setUpWithError()
        continueAfterFailure = false

        app = XCUIApplication()
        app.launch()
    }

    override func tearDownWithError() throws {
        app = nil
        try super.tearDownWithError()
    }

    // Helper methods
    func waitForElement(_ element: XCUIElement, timeout: TimeInterval = 5) -> Bool {
        return element.waitForExistence(timeout: timeout)
    }

    func tapAndWait(_ element: XCUIElement, timeout: TimeInterval = 2) {
        XCTAssertTrue(waitForElement(element), "Element \(element) not found")
        element.tap()
        // Give UI time to update
        Thread.sleep(forTimeInterval: timeout)
    }
}
