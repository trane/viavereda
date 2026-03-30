import Foundation

public struct UserSettings: Codable, Sendable {
    public var selectedPresetId: String?
    public var cardsPerSession: Int
    public var language: AppLanguage

    public init(
        selectedPresetId: String? = nil,
        cardsPerSession: Int = 10,
        language: AppLanguage = .portuguese
    ) {
        self.selectedPresetId = selectedPresetId
        self.cardsPerSession = cardsPerSession
        self.language = language
    }
}

public protocol SettingsRepository: Sendable {
    func getSettings() async throws -> UserSettings
    func saveSettings(_ settings: UserSettings) async throws
}
