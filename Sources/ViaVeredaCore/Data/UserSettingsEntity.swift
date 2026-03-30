import Foundation
import SwiftData

@Model
public final class UserSettingsEntity {
    @Attribute(.unique) public var id: String
    public var selectedPresetId: String?
    public var cardsPerSession: Int
    public var language: String?

    public init(from settings: UserSettings) {
        self.id = "singleton"
        self.selectedPresetId = settings.selectedPresetId
        self.cardsPerSession = settings.cardsPerSession
        self.language = settings.language.rawValue
    }

    public func toUserSettings() -> UserSettings {
        let languageValue = language.flatMap { AppLanguage(rawValue: $0) } ?? .portuguese
        return UserSettings(
            selectedPresetId: selectedPresetId,
            cardsPerSession: cardsPerSession,
            language: languageValue
        )
    }

    public func update(from settings: UserSettings) {
        self.selectedPresetId = settings.selectedPresetId
        self.cardsPerSession = settings.cardsPerSession
        self.language = settings.language.rawValue
    }
}
