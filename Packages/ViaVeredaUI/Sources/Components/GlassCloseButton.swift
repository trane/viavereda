import SwiftUI

// MARK: - Glass Close Button

/// A circular close button with liquid glass styling.
///
/// On iOS 26+, uses the native `glassEffect` modifier for true liquid glass appearance
/// with interactive scaling, bouncing, and shimmer effects.
///
/// On earlier iOS versions, falls back to a material-based glass appearance
/// that matches the app's existing glass morphism design language.
///
/// Usage:
/// ```swift
/// GlassCloseButton(action: { dismiss() })
///     .accessibilityIdentifier("closeButton")
/// ```
public struct GlassCloseButton: View {
    @Environment(\.theme) var theme
    @Environment(\.accessibilityReduceTransparency) var reduceTransparency

    let action: () -> Void

    /// Creates a glass close button.
    /// - Parameter action: The action to perform when the button is tapped.
    public init(action: @escaping () -> Void) {
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            glassButtonContent
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var glassButtonContent: some View {
        #if compiler(>=6.1) && canImport(SwiftUI, _underlyingVersion: 6.1)
        if #available(iOS 26.0, macOS 26.0, *) {
            liquidGlassContent
        } else {
            fallbackGlassContent
        }
        #else
        fallbackGlassContent
        #endif
    }

    // MARK: - iOS 26+ Liquid Glass

    #if compiler(>=6.1) && canImport(SwiftUI, _underlyingVersion: 6.1)
    @available(iOS 26.0, macOS 26.0, *)
    private var liquidGlassContent: some View {
        Image(systemName: "xmark")
            .font(.system(size: 14, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 36, height: 36)
            .glassEffect(.regular.interactive(), in: .circle)
    }
    #endif

    // MARK: - Fallback Glass (iOS 17-25)

    private var fallbackGlassContent: some View {
        Image(systemName: "xmark")
            .font(.system(size: 14, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 36, height: 36)
            .background {
                if reduceTransparency {
                    Circle()
                        .fill(theme.secondaryBackground)
                } else {
                    Circle()
                        .fill(theme.secondaryGlassMaterial)
                        .overlay {
                            Circle()
                                .fill(theme.glassTint.opacity(0.15))
                        }
                }
            }
            .clipShape(Circle())
    }
}

// MARK: - Preview

#Preview("Glass Close Button") {
    ZStack {
        LinearGradient(
            colors: [.blue, .purple, .pink],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()

        VStack(spacing: 40) {
            Text("Glass Close Button")
                .font(.title)
                .foregroundStyle(.white)

            GlassCloseButton(action: {})
        }
    }
}

#Preview("Glass Close Button - On Card") {
    ZStack {
        LinearGradient(
            colors: [.blue, .purple, .pink],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()

        VStack {
            HStack {
                Spacer()
                GlassCloseButton(action: {})
            }
            .padding()

            Spacer()

            Text("Card Content")
                .foregroundStyle(.white)

            Spacer()
        }
        .frame(width: 300, height: 400)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 24))
    }
}
