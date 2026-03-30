import SwiftUI
import ViaVeredaCore

// MARK: - Navigation Destinations

/// Represents all possible navigation destinations in the app.
/// Used with NavigationStack's path-based routing for type-safe navigation.
///
/// Note: Complex data like card arrays are stored separately on the router
/// rather than in the path enum, since NavigationPath requires Hashable conformance.
enum AppDestination: Hashable {
    /// Practice session - cards are stored on NavigationRouter.sessionCards
    case practiceSession

    /// Settings screen (presented as sheet, but can be pushed if needed)
    case settings
}

// MARK: - Navigation Router

/// Centralized navigation state manager using NavigationStack's path binding.
/// Provides programmatic navigation control throughout the app.
@Observable
final class NavigationRouter {
    /// The navigation path for the main NavigationStack
    var path = NavigationPath()

    /// Settings sheet presentation state (sheets use separate binding)
    var showingSettings = false

    /// Cards for the current practice session (stored separately from path)
    /// This is set before navigating to practice and cleared when popping back
    var sessionCards: [AnyCard] = []

    /// The session type for the last started practice session (used for zoom transitions)
    var lastSessionType: SessionType?

    // MARK: - Navigation Actions

    /// Navigate to practice session with the given cards and session type
    func navigateToPractice(cards: [AnyCard], type: SessionType) {
        sessionCards = cards
        lastSessionType = type
        path.append(AppDestination.practiceSession)
    }

    /// Show the settings sheet
    func showSettings() {
        showingSettings = true
    }

    /// Hide the settings sheet
    func hideSettings() {
        showingSettings = false
    }

    /// Pop to the root view
    func popToRoot() {
        path = NavigationPath()
        sessionCards = []
        lastSessionType = nil
    }

    /// Pop the last destination from the stack
    func pop() {
        guard !path.isEmpty else { return }
        path.removeLast()
        // Clear session state when popping from practice
        if path.isEmpty {
            sessionCards = []
            lastSessionType = nil
        }
    }
}
