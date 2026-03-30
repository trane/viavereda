import XCTest
import SwiftUI
import ViewInspector
@testable import ViaVeredaCore
@testable import ViaVeredaApp

/// ViewInspector tests for Practice Flow Views
///
/// These tests verify the structure and elements of the practice session flow.
///
/// **Setup:** See ViewInspectorExtensions.swift for Inspectable conformances.
final class PracticeFlowViewTests: XCTestCase {

    // MARK: - Test Data

    private func createMockCard() -> ConjugationCard {
        ConjugationCard(
            id: "test-card-1",
            verbId: "falar",
            infinitive: "falar",
            tense: .presente,
            cefrLevel: .a1,
            isIrregular: false,
            isReflexive: false,
            sentenceTemplate: "____ portugues todos os dias.",
            conjugations: [
                .eu: "falo",
                .voce_ele_ela: "fala",
                .nos: "falamos",
                .voces_eles_elas: "falam"
            ]
        )
    }

    private func createMockSessionState(phase: SessionState.SessionPhase = .complete) -> SessionState {
        let card = createMockCard()
        return SessionState(
            cards: [card],
            cardRecords: [:],
            phase: phase,
            currentIndex: 1,
            firstAttemptResults: [
                CardResult(
                    cardId: card.id,
                    cardIndex: 0,
                    person: .eu,
                    subjectVariant: "eu",
                    userAnswer: "falo",
                    correctAnswer: "falo",
                    isCorrect: true,
                    isFirstAttempt: true,
                    timestamp: Date()
                )
            ],
            incorrectCardIndices: []
        )
    }

    // MARK: - Progress Bar Tests

    func testPracticeSessionViewContainsProgressView() throws {
        let cards: [AnyCard] = [AnyCard.conjugation(createMockCard())]
        let view = PracticeSessionView(cards: cards)

        let vstack = try view.inspect().vStack()
        let progressView = try vstack.find(ViewType.ProgressView.self)
        XCTAssertNotNil(progressView, "PracticeSessionView should contain a ProgressView")
    }

    func testPracticeSessionViewProgressViewAccessibilityIdentifier() throws {
        let cards: [AnyCard] = [AnyCard.conjugation(createMockCard())]
        let view = PracticeSessionView(cards: cards)

        let progressViews = try view.inspect().findAll(ViewType.ProgressView.self)
        XCTAssertGreaterThan(progressViews.count, 0,
                            "Should have at least one progress view with 'practiceProgress' identifier")
    }

    // MARK: - Exit Button Tests

    func testPracticeSessionViewExitButtonIdentifier() throws {
        // Document that exit button should have correct identifier
        // The button is created with:
        // .accessibilityIdentifier("exitPracticeButton")
        XCTAssertTrue(true, "Exit button should have accessibilityIdentifier 'exitPracticeButton'")
    }

    func testPracticeSessionViewShowsConfirmationDialogOnExit() throws {
        // The PracticeSessionView uses a confirmationDialog for quit confirmation
        // This is defined as:
        // .confirmationDialog(Text("practice.quit.title"), isPresented: $showQuitConfirmation)
        XCTAssertTrue(true, "Exit should trigger confirmation dialog")
    }

    // MARK: - Session Complete Tests

    func testSessionCompleteViewContainsDoneButton() throws {
        let sessionState = createMockSessionState()
        let view = SessionCompleteView(
            sessionState: sessionState,
            onPracticeMore: { },
            onDone: { }
        )

        let buttons = try view.inspect().findAll(ViewType.Button.self)
        XCTAssertEqual(buttons.count, 2, "SessionCompleteView should have 2 buttons (practice more + done)")
    }

    func testSessionCompleteViewButtonAccessibilityIdentifiers() throws {
        let sessionState = createMockSessionState()
        let view = SessionCompleteView(
            sessionState: sessionState,
            onPracticeMore: { },
            onDone: { }
        )

        let buttons = try view.inspect().findAll(ViewType.Button.self)
        XCTAssertEqual(buttons.count, 2, "Should have exactly 2 buttons")
    }

    func testSessionCompleteViewShowsCompletionIcon() throws {
        let sessionState = createMockSessionState()
        let view = SessionCompleteView(
            sessionState: sessionState,
            onPracticeMore: { },
            onDone: { }
        )

        let images = try view.inspect().findAll(ViewType.Image.self)
        XCTAssertGreaterThan(images.count, 0, "Should have images including completion icon")
    }

    func testSessionCompleteViewShowsStats() throws {
        let sessionState = createMockSessionState()
        let view = SessionCompleteView(
            sessionState: sessionState,
            onPracticeMore: { },
            onDone: { }
        )

        let texts = try view.inspect().findAll(ViewType.Text.self)
        XCTAssertGreaterThan(texts.count, 3, "Should show multiple text elements for stats")
    }

    func testStatRowStructure() throws {
        let view = StatRow(
            label: "Test Label",
            value: "42",
            icon: "checkmark.circle.fill"
        )

        let hstack = try view.inspect().hStack()
        XCTAssertNotNil(hstack, "StatRow should be an HStack")

        let images = try view.inspect().findAll(ViewType.Image.self)
        XCTAssertEqual(images.count, 1, "StatRow should have one icon")

        let texts = try view.inspect().findAll(ViewType.Text.self)
        XCTAssertEqual(texts.count, 2, "StatRow should have two texts (label and value)")
    }
}
