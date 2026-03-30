import SwiftUI

// MARK: - Glass Card Modifier

public struct GlassCardModifier: ViewModifier {
    @Environment(\.theme) var theme
    @Environment(\.accessibilityReduceTransparency) var reduceTransparency

    public init() {}

    public func body(content: Content) -> some View {
        if reduceTransparency {
            content
                .background(theme.secondaryBackground)
                .clipShape(RoundedRectangle(cornerRadius: 16))
        } else {
            content
                .background(theme.primaryGlassMaterial)
                .background(theme.glassTint.opacity(0.2))
                .clipShape(RoundedRectangle(cornerRadius: 16))
        }
    }
}

// MARK: - Glass Tag Modifier

public struct GlassTagModifier: ViewModifier {
    @Environment(\.theme) var theme
    @Environment(\.accessibilityReduceTransparency) var reduceTransparency

    public init() {}

    public func body(content: Content) -> some View {
        if reduceTransparency {
            content
                .background(theme.secondaryBackground.opacity(0.5))
                .clipShape(Capsule())
        } else {
            content
                .background(theme.secondaryGlassMaterial)
                .background(theme.glassTint.opacity(0.15))
                .clipShape(Capsule())
        }
    }
}

// MARK: - View Extensions

public extension View {
    /// Applies glass card styling with primary glass material and rounded corners
    func glassCard() -> some View {
        modifier(GlassCardModifier())
    }

    /// Applies glass tag styling with secondary glass material and capsule shape
    func glassTag() -> some View {
        modifier(GlassTagModifier())
    }
}
