import SwiftUI

protocol Theme {
    var primary: Color { get }
    var secondary: Color { get }
    var accent: Color { get }
    var success: Color { get }
    var error: Color { get }
    var background: Color { get }
    var secondaryBackground: Color { get }
    var text: Color { get }
    var secondaryText: Color { get }
}

struct BrazilianTheme: Theme {
    var primary: Color { .brazilianGreen }
    var secondary: Color { .brazilianYellow }
    var accent: Color { Color(red: 0, green: 0.318, blue: 0.729) } // Brazilian blue
    var success: Color { .green }
    var error: Color { .red }
    var background: Color { Color(.systemBackground) }
    var secondaryBackground: Color { Color(.secondarySystemBackground) }
    var text: Color { Color(.label) }
    var secondaryText: Color { Color(.secondaryLabel) }
}

// Environment integration
struct ThemeKey: EnvironmentKey {
    static let defaultValue: Theme = BrazilianTheme()
}

extension EnvironmentValues {
    var theme: Theme {
        get { self[ThemeKey.self] }
        set { self[ThemeKey.self] = newValue }
    }
}

extension View {
    func theme(_ theme: Theme) -> some View {
        environment(\.theme, theme)
    }
}
