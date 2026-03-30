import Foundation

public struct UserSettings: Codable, Sendable {
    public var selectedCEFRLevels: Set<CEFRLevel>

    public init(selectedCEFRLevels: Set<CEFRLevel> = Set(CEFRLevel.allCases)) {
        self.selectedCEFRLevels = selectedCEFRLevels
    }
}

public protocol SettingsRepository: Sendable {
    func getSettings() async throws -> UserSettings
    func saveSettings(_ settings: UserSettings) async throws
}
