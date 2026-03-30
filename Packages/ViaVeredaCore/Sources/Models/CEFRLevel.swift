import Foundation

public enum CEFRLevel: String, Codable, CaseIterable, Comparable, Sendable {
    case a1, a2, b1, b2, c1, c2

    public var displayName: String {
        rawValue.uppercased()
    }

    /// Returns all CEFR levels from A1 up to and including this level.
    ///
    /// Example: `.b1.allLevelsUpToSelf` returns `[.a1, .a2, .b1]`
    public var allLevelsUpToSelf: Set<CEFRLevel> {
        Set(CEFRLevel.allCases.filter { $0 <= self })
    }

    public static func < (lhs: CEFRLevel, rhs: CEFRLevel) -> Bool {
        let order: [CEFRLevel] = [.a1, .a2, .b1, .b2, .c1, .c2]
        guard let lhsIndex = order.firstIndex(of: lhs),
              let rhsIndex = order.firstIndex(of: rhs) else {
            return false
        }
        return lhsIndex < rhsIndex
    }
}
