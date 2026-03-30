import Foundation

public enum AppLanguage: String, Codable, CaseIterable, Sendable {
    case english = "en"
    case portuguese = "pt-BR"

    public var displayName: String {
        switch self {
        case .english: return "English"
        case .portuguese: return "Português"
        }
    }
}
