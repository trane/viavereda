import SwiftUI

public extension Color {
    static let brazilianGreen = Color(red: 0, green: 0.592, blue: 0.224) // #009739
    static let brazilianYellow = Color(red: 1, green: 0.875, blue: 0) // #FFDF00

    static let correctAnswer = Color.green.opacity(0.2)
    static let incorrectAnswer = Color.red.opacity(0.2)
}

public extension ShapeStyle where Self == Color {
    static var brazilianGreen: Color { .brazilianGreen }
    static var brazilianYellow: Color { .brazilianYellow }
}

// MARK: - Theme Protocol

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

// MARK: - Environment Integration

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
