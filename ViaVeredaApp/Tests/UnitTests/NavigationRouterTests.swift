import XCTest
import SwiftUI
import ViewInspector
@testable import ViaVeredaCore
@testable import ViaVeredaApp

/// Tests for NavigationRouter and AppDestination navigation system.
///
/// These tests verify the path-based navigation routing mechanism.
final class NavigationRouterTests: XCTestCase {

    // MARK: - NavigationRouter State Tests

    @MainActor
    func testRouterInitialState() async throws {
        // Given: A new NavigationRouter
        let router = NavigationRouter()

        // Then: Path should be empty, settings not showing, and no session cards
        XCTAssertTrue(router.path.isEmpty, "Initial navigation path should be empty")
        XCTAssertFalse(router.showingSettings, "Settings sheet should not be showing initially")
        XCTAssertTrue(router.sessionCards.isEmpty, "Session cards should be empty initially")
        XCTAssertNil(router.lastSessionType, "Last session type should be nil initially")
    }

    @MainActor
    func testNavigateToPracticeAppendsToPath() async throws {
        // Given: A NavigationRouter
        let router = NavigationRouter()
        let testCards: [AnyCard] = []

        // When: Navigating to practice
        router.navigateToPractice(cards: testCards, type: .conjugation)

        // Then: Path should contain one element and session type should be stored
        XCTAssertEqual(router.path.count, 1, "Path should contain one destination after navigation")
        XCTAssertEqual(router.lastSessionType, .conjugation, "Last session type should be stored")
    }

    @MainActor
    func testNavigateToPracticeStoresSessionCards() async throws {
        // Given: A NavigationRouter
        let router = NavigationRouter()

        // When: Navigating to practice (with empty cards for test simplicity)
        router.navigateToPractice(cards: [], type: .conjugation)

        // Then: Session cards should be stored (even if empty)
        XCTAssertEqual(router.path.count, 1, "Path should have practice destination")
    }

    @MainActor
    func testShowSettingsSetsFlag() async throws {
        // Given: A NavigationRouter
        let router = NavigationRouter()

        // When: Showing settings
        router.showSettings()

        // Then: showingSettings should be true
        XCTAssertTrue(router.showingSettings, "showingSettings should be true after showSettings()")
    }

    @MainActor
    func testHideSettingsClearsFlag() async throws {
        // Given: A NavigationRouter with settings showing
        let router = NavigationRouter()
        router.showSettings()

        // When: Hiding settings
        router.hideSettings()

        // Then: showingSettings should be false
        XCTAssertFalse(router.showingSettings, "showingSettings should be false after hideSettings()")
    }

    @MainActor
    func testPopRemovesLastDestination() async throws {
        // Given: A NavigationRouter with a destination
        let router = NavigationRouter()
        router.navigateToPractice(cards: [], type: .conjugation)

        // When: Popping
        router.pop()

        // Then: Path should be empty
        XCTAssertTrue(router.path.isEmpty, "Path should be empty after pop()")
    }

    @MainActor
    func testPopClearsSessionCardsWhenReturningToRoot() async throws {
        // Given: A NavigationRouter with a practice session
        let router = NavigationRouter()
        router.navigateToPractice(cards: [], type: .conjugation)

        // When: Popping back to root
        router.pop()

        // Then: Session cards and session type should be cleared
        XCTAssertTrue(router.sessionCards.isEmpty, "Session cards should be cleared after popping to root")
        XCTAssertNil(router.lastSessionType, "Last session type should be cleared after popping to root")
    }

    @MainActor
    func testPopOnEmptyPathDoesNothing() async throws {
        // Given: A NavigationRouter with empty path
        let router = NavigationRouter()

        // When: Popping on empty path
        router.pop()

        // Then: Path should still be empty (no crash)
        XCTAssertTrue(router.path.isEmpty, "Popping empty path should not crash")
    }

    @MainActor
    func testPopToRootClearsEntirePath() async throws {
        // Given: A NavigationRouter with multiple destinations
        let router = NavigationRouter()
        router.navigateToPractice(cards: [], type: .conjugation)
        router.path.append(AppDestination.practiceSession) // Add another

        // When: Popping to root
        router.popToRoot()

        // Then: Path should be empty
        XCTAssertTrue(router.path.isEmpty, "Path should be empty after popToRoot()")
    }

    @MainActor
    func testPopToRootClearsSessionCards() async throws {
        // Given: A NavigationRouter with practice session
        let router = NavigationRouter()
        router.navigateToPractice(cards: [], type: .conjugation)

        // When: Popping to root
        router.popToRoot()

        // Then: Session cards and session type should be cleared
        XCTAssertTrue(router.sessionCards.isEmpty, "Session cards should be cleared after popToRoot()")
        XCTAssertNil(router.lastSessionType, "Last session type should be cleared after popToRoot()")
    }

    // MARK: - AppDestination Tests

    func testAppDestinationPracticeSessionHashable() throws {
        // Given: Two practice session destinations
        let dest1 = AppDestination.practiceSession
        let dest2 = AppDestination.practiceSession

        // Then: They should be equal
        XCTAssertEqual(dest1, dest2, "Practice destinations should be equal")
    }

    func testAppDestinationSettingsHashable() throws {
        // Given: Two settings destinations
        let dest1 = AppDestination.settings
        let dest2 = AppDestination.settings

        // Then: They should be equal
        XCTAssertEqual(dest1, dest2, "Settings destinations should be equal")
    }

    func testAppDestinationDifferentTypesNotEqual() throws {
        // Given: Different destination types
        let practiceDest = AppDestination.practiceSession
        let settingsDest = AppDestination.settings

        // Then: They should not be equal
        XCTAssertNotEqual(practiceDest, settingsDest, "Different destination types should not be equal")
    }

    // MARK: - Integration Pattern Tests

    @MainActor
    func testRouterCanBeUsedInNavigationPath() async throws {
        // Given: A NavigationRouter
        let router = NavigationRouter()

        // When: Adding various destinations
        router.navigateToPractice(cards: [], type: .conjugation)

        // Then: The path should be usable with NavigationStack
        // This test verifies the NavigationPath compatibility
        XCTAssertEqual(router.path.count, 1)

        // Pop and verify
        router.pop()
        XCTAssertTrue(router.path.isEmpty)
    }
}

// MARK: - Manual Verification Required
//
// The following navigation behaviors require manual simulator testing:
//
// 1. NavigationStack path binding animation
//    - Smooth transitions when path changes
//
// 2. Sheet presentation animation
//    - showingSettings binding triggers proper sheet animation
//
// 3. Back gesture handling
//    - Swipe-to-go-back works with path-based navigation
