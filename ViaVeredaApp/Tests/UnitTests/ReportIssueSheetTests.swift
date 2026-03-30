import XCTest
import SwiftUI
import ViewInspector
@testable import ViaVeredaCore
@testable import ViaVeredaApp

/// ViewInspector tests for ReportIssueSheet
final class ReportIssueSheetTests: XCTestCase {

    // MARK: - Structure Tests

    func testReportIssueSheetShowsFields() throws {
        let sheet = ReportIssueSheet(
            cardId: "test-card",
            cardType: .conjugation,
            onSubmit: { _ in },
            onCancel: {}
        )

        // Verify the icon is present
        XCTAssertNoThrow(try sheet.inspect().find(viewWithAccessibilityIdentifier: "reportIssueIcon"))

        // Verify the comment field is present
        XCTAssertNoThrow(try sheet.inspect().find(viewWithAccessibilityIdentifier: "reportIssueComment"))

        // Verify the submit button is present
        XCTAssertNoThrow(try sheet.inspect().find(viewWithAccessibilityIdentifier: "submitReportButton"))

        // Verify the cancel button is present
        XCTAssertNoThrow(try sheet.inspect().find(viewWithAccessibilityIdentifier: "cancelReportButton"))
    }

    func testCancelButtonDismissesSheet() throws {
        var cancelCalled = false
        let expectation = XCTestExpectation(description: "Cancel called")

        let sheet = ReportIssueSheet(
            cardId: "test-card",
            cardType: .conjugation,
            onSubmit: { _ in },
            onCancel: {
                cancelCalled = true
                expectation.fulfill()
            }
        )

        // Find and tap the cancel button
        let cancelButton = try sheet.inspect().find(viewWithAccessibilityIdentifier: "cancelReportButton")
        try cancelButton.button().tap()

        wait(for: [expectation], timeout: 1.0)

        XCTAssertTrue(cancelCalled)
    }

    func testSubmitButtonCallsOnSubmit() throws {
        var submittedReport: CardIssueReport?
        let expectation = XCTestExpectation(description: "Report submitted")

        let sheet = ReportIssueSheet(
            cardId: "test-card",
            cardType: .conjugation,
            onSubmit: { report in
                submittedReport = report
                expectation.fulfill()
            },
            onCancel: {}
        )

        // Find and tap the submit button
        let submitButton = try sheet.inspect().find(viewWithAccessibilityIdentifier: "submitReportButton")
        try submitButton.button().tap()

        wait(for: [expectation], timeout: 1.0)

        // Verify the report was submitted with correct card info
        XCTAssertNotNil(submittedReport)
        XCTAssertEqual(submittedReport?.cardId, "test-card")
        XCTAssertEqual(submittedReport?.cardType, .conjugation)
        XCTAssertNil(submittedReport?.comment) // No comment entered
    }
}
