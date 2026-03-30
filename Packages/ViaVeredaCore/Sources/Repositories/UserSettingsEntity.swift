import Foundation
import SwiftData

@Model
public final class UserSettingsEntity {
    @Attribute(.unique) public var id: String
    public var selectedPresetId: String?
    public var cardsPerSession: Int
    public var language: String?
    public var conjugationPracticeEnabled: Bool = true
    public var vocabularyPracticeEnabled: Bool = true
    public var vocabMaxCEFRLevel: String = "b1"

    public init(from settings: UserSettings) {
        self.id = "singleton"
        self.selectedPresetId = settings.selectedPresetId
        self.cardsPerSession = settings.cardsPerSession
        self.language = settings.language.rawValue
        self.conjugationPracticeEnabled = settings.conjugationPracticeEnabled
        self.vocabularyPracticeEnabled = settings.vocabularyPracticeEnabled
        self.vocabMaxCEFRLevel = settings.vocabMaxCEFRLevel.rawValue
    }

    public func toUserSettings() -> UserSettings {
        let languageValue = language.flatMap { AppLanguage(rawValue: $0) } ?? .portuguese
        let cefrLevel = CEFRLevel(rawValue: vocabMaxCEFRLevel) ?? .b1
        return UserSettings(
            selectedPresetId: selectedPresetId,
            cardsPerSession: cardsPerSession,
            language: languageValue,
            conjugationPracticeEnabled: conjugationPracticeEnabled,
            vocabularyPracticeEnabled: vocabularyPracticeEnabled,
            vocabMaxCEFRLevel: cefrLevel
        )
    }

    public func update(from settings: UserSettings) {
        self.selectedPresetId = settings.selectedPresetId
        self.cardsPerSession = settings.cardsPerSession
        self.language = settings.language.rawValue
        self.conjugationPracticeEnabled = settings.conjugationPracticeEnabled
        self.vocabularyPracticeEnabled = settings.vocabularyPracticeEnabled
        self.vocabMaxCEFRLevel = settings.vocabMaxCEFRLevel.rawValue
    }
}
