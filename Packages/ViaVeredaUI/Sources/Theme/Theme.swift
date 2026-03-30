import SwiftUI

public protocol Theme: Sendable {
    var primary: Color { get }
    var secondary: Color { get }
    var accent: Color { get }
    var success: Color { get }
    var error: Color { get }
    var warning: Color { get }
    var background: Color { get }
    var secondaryBackground: Color { get }
    var text: Color { get }
    var secondaryText: Color { get }

    // Glass morphism
    var primaryGlassMaterial: Material { get }
    var secondaryGlassMaterial: Material { get }
    var glassTint: Color { get }
}

public struct BrazilianTheme: Theme, Sendable {
    public init() {}

    public var primary: Color { .brazilianGreen }
    public var secondary: Color { .brazilianYellow }
    public var accent: Color { Color(red: 0, green: 0.318, blue: 0.729) } // Brazilian blue
    public var success: Color { .green }
    public var error: Color { .red }
    public var warning: Color { .yellow }

    #if os(iOS)
    public var background: Color { Color(uiColor: .systemBackground) }
    public var secondaryBackground: Color { Color(uiColor: .secondarySystemBackground) }
    public var text: Color { Color(uiColor: .label) }
    public var secondaryText: Color { Color(uiColor: .secondaryLabel) }
    #else
    public var background: Color { Color(nsColor: .windowBackgroundColor) }
    public var secondaryBackground: Color { Color(nsColor: .controlBackgroundColor) }
    public var text: Color { Color(nsColor: .labelColor) }
    public var secondaryText: Color { Color(nsColor: .secondaryLabelColor) }
    #endif

    // Glass morphism
    public var primaryGlassMaterial: Material { .ultraThinMaterial }
    public var secondaryGlassMaterial: Material { .thin }
    public var glassTint: Color { .white.opacity(0.1) }
}

// Environment integration
public struct ThemeKey: EnvironmentKey {
    public static let defaultValue: any Theme = BrazilianTheme()
}

public extension EnvironmentValues {
    var theme: any Theme {
        get { self[ThemeKey.self] }
        set { self[ThemeKey.self] = newValue }
    }
}

public extension View {
    func theme(_ theme: any Theme) -> some View {
        environment(\.theme, theme)
    }
}
