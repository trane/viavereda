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
