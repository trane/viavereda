import SwiftUI
import ViewInspector
@testable import ViaVeredaCore
@testable import ViaVeredaApp
import ViaVeredaUI

/// ViewInspector conformance for app views
///
/// NOTE: As of ViewInspector 0.10.x, the `Inspectable` protocol is deprecated
/// and conformance is no longer required. Views are now inspectable by default.
///
/// This file is kept for documentation purposes and to maintain compatibility
/// with any custom inspection extensions that may be added in the future.

// MARK: - Custom Extensions
//
// Add any custom ViewInspector extensions here if needed.
// For example, InspectableSheet conformances for sheet testing.

// MARK: - InspectableSheet Conformance
// Required for testing sheets with ViewInspector
extension InspectableSheet: @retroactive BasePopupPresenter {}
extension InspectableSheet: @retroactive PopupPresenter { }
