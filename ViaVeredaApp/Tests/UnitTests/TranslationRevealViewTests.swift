import XCTest
import SwiftUI
import ViewInspector
@testable import ViaVeredaCore
@testable import ViaVeredaApp

/// Tests for TranslationRevealView state transitions
///
/// This view implements two-state translation disclosure:
/// - State 0: Hidden - shows "Tap to see translation"
/// - State 1+: Translation visible (stays revealed)
final class TranslationRevealViewTests: XCTestCase {

    // MARK: - State 0: Hidden State Tests

    func testHiddenStateShowsPrompt() throws {
        let state = Binding<Int>(wrappedValue: 0)
        let sut = TranslationRevealView(
            revealState: state,
            translationNatural: "I speak Portuguese with my kids."
        )

        // State 0 should show the hidden prompt
        let prompt = try sut.inspect().find(viewWithAccessibilityIdentifier: "translationHiddenPrompt")
        XCTAssertNotNil(prompt)
    }

    func testHiddenStateDoesNotShowTranslation() throws {
        let state = Binding<Int>(wrappedValue: 0)
        let sut = TranslationRevealView(
            revealState: state,
            translationNatural: "I speak Portuguese with my kids."
        )

        // State 0 should NOT show the natural translation
        XCTAssertThrowsError(
            try sut.inspect().find(viewWithAccessibilityIdentifier: "translationNatural"),
            "Natural translation should not be visible in hidden state"
        )
    }

    // MARK: - State 1: Revealed Translation Tests

    func testRevealedStateShowsTranslation() throws {
        let state = Binding<Int>(wrappedValue: 1)
        let sut = TranslationRevealView(
            revealState: state,
            translationNatural: "I speak Portuguese with my kids."
        )

        // State 1 should show the natural translation
        let naturalText = try sut.inspect().find(viewWithAccessibilityIdentifier: "translationNatural")
        let textString = try naturalText.text().string()
        XCTAssertEqual(textString, "I speak Portuguese with my kids.")
    }

    func testRevealedStateDoesNotShowHiddenPrompt() throws {
        let state = Binding<Int>(wrappedValue: 1)
        let sut = TranslationRevealView(
            revealState: state,
            translationNatural: "I speak Portuguese with my kids."
        )

        // State 1 should NOT show the hidden prompt
        XCTAssertThrowsError(
            try sut.inspect().find(viewWithAccessibilityIdentifier: "translationHiddenPrompt"),
            "Hidden prompt should not be visible in revealed state"
        )
    }

    // MARK: - State Transition Tests

    func testTapFromHiddenAdvancesToRevealed() throws {
        let state = Binding<Int>(wrappedValue: 0)
        let sut = TranslationRevealView(
            revealState: state,
            translationNatural: "I speak Portuguese with my kids."
        )

        // Initial state should be 0
        XCTAssertEqual(state.wrappedValue, 0)

        // Tap the button
        let button = try sut.inspect().find(viewWithAccessibilityIdentifier: "translationRevealButton")
        try button.button().tap()

        // State should advance to 1
        XCTAssertEqual(state.wrappedValue, 1)
    }

    func testTapFromRevealedStaysRevealed() throws {
        let state = Binding<Int>(wrappedValue: 1)
        let sut = TranslationRevealView(
            revealState: state,
            translationNatural: "I speak Portuguese with my kids."
        )

        // Initial state should be 1
        XCTAssertEqual(state.wrappedValue, 1)

        // Tap the button
        let button = try sut.inspect().find(viewWithAccessibilityIdentifier: "translationRevealButton")
        try button.button().tap()

        // State should remain at 1 (no cycling back)
        XCTAssertEqual(state.wrappedValue, 1)
    }

    func testHigherStateStaysRevealed() throws {
        let state = Binding<Int>(wrappedValue: 5)
        let sut = TranslationRevealView(
            revealState: state,
            translationNatural: "I speak Portuguese with my kids."
        )

        // State 5 should still show translation content
        let naturalText = try sut.inspect().find(viewWithAccessibilityIdentifier: "translationNatural")
        XCTAssertNotNil(naturalText)

        // Tap should not change state
        let button = try sut.inspect().find(viewWithAccessibilityIdentifier: "translationRevealButton")
        try button.button().tap()

        XCTAssertEqual(state.wrappedValue, 5)
    }

    // MARK: - Edge Case Tests

    func testNoTranslationShowsEmptyView() throws {
        let state = Binding<Int>(wrappedValue: 1)
        let sut = TranslationRevealView(
            revealState: state,
            translationNatural: nil
        )

        // Should not throw, but no translation content should be visible
        XCTAssertThrowsError(
            try sut.inspect().find(viewWithAccessibilityIdentifier: "translationNatural"),
            "No natural translation should be visible when nil"
        )
    }
}
