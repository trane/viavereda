import SwiftUI

/// A wrapper modifier that makes sheets testable with ViewInspector.
///
/// Usage:
/// ```swift
/// .inspectableSheet(isPresented: $showSheet) {
///     SheetContent()
/// }
/// ```
///
/// In tests, add conformance:
/// ```swift
/// extension InspectableSheet: PopupPresenter { }
/// ```
public struct InspectableSheet<SheetContent: View>: ViewModifier {
    public typealias Popup = SheetContent

    public let isPresented: Binding<Bool>
    public let onDismiss: (() -> Void)?
    public let popupBuilder: () -> SheetContent

    public init(
        isPresented: Binding<Bool>,
        onDismiss: (() -> Void)? = nil,
        popupBuilder: @escaping () -> SheetContent
    ) {
        self.isPresented = isPresented
        self.onDismiss = onDismiss
        self.popupBuilder = popupBuilder
    }

    public func body(content: Content) -> some View {
        content.sheet(isPresented: isPresented, onDismiss: onDismiss) {
            self.popupBuilder()
        }
    }
}

public extension View {
    /// Presents a sheet that is testable with ViewInspector.
    ///
    /// Use this instead of `.sheet(isPresented:content:)` when the sheet
    /// needs to be inspected in unit tests.
    func inspectableSheet<Content: View>(
        isPresented: Binding<Bool>,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        modifier(InspectableSheet(
            isPresented: isPresented,
            onDismiss: onDismiss,
            popupBuilder: content
        ))
    }
}
