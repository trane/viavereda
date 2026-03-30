import Foundation

public struct UserSettings: Codable, Sendable {
    public var selectedPresetId: String?
    public var cardsPerSession: Int
    public var language: AppLanguage
    public var conjugationPracticeEnabled: Bool
    public var vocabularyPracticeEnabled: Bool
    public var vocabMaxCEFRLevel: CEFRLevel

    public init(
        selectedPresetId: String? = nil,
        cardsPerSession: Int = 10,
        language: AppLanguage = .portuguese,
        conjugationPracticeEnabled: Bool = true,
        vocabularyPracticeEnabled: Bool = true,
        vocabMaxCEFRLevel: CEFRLevel = .b1
    ) {
        self.selectedPresetId = selectedPresetId
        self.cardsPerSession = cardsPerSession
        self.language = language
        self.conjugationPracticeEnabled = conjugationPracticeEnabled
        self.vocabularyPracticeEnabled = vocabularyPracticeEnabled
        self.vocabMaxCEFRLevel = vocabMaxCEFRLevel
    }

    // MARK: - Codable (with migration support)

    enum CodingKeys: String, CodingKey {
        case selectedPresetId, cardsPerSession, language
        case conjugationPracticeEnabled, vocabularyPracticeEnabled
        case vocabMaxCEFRLevel
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        selectedPresetId = try container.decodeIfPresent(String.self, forKey: .selectedPresetId)
        cardsPerSession = try container.decodeIfPresent(Int.self, forKey: .cardsPerSession) ?? 10
        language = try container.decodeIfPresent(AppLanguage.self, forKey: .language) ?? .portuguese
        conjugationPracticeEnabled = try container.decodeIfPresent(Bool.self, forKey: .conjugationPracticeEnabled) ?? true
        vocabularyPracticeEnabled = try container.decodeIfPresent(Bool.self, forKey: .vocabularyPracticeEnabled) ?? true

        // Migration - defaults to B1 for existing users
        vocabMaxCEFRLevel = try container.decodeIfPresent(CEFRLevel.self, forKey: .vocabMaxCEFRLevel) ?? .b1
    }
}

public protocol SettingsRepository: Sendable {
    func getSettings() async throws -> UserSettings
    func saveSettings(_ settings: UserSettings) async throws
}
