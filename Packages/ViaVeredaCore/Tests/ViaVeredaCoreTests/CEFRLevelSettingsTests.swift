import Testing
import Foundation
@testable import ViaVeredaCore

@Suite("CEFR Level Settings Tests")
struct CEFRLevelSettingsTests {

    // MARK: - CEFRLevel Helper Tests

    @Test("allLevelsUpToSelf returns correct levels for A1")
    func allLevelsUpToA1() {
        let levels = CEFRLevel.a1.allLevelsUpToSelf
        #expect(levels == Set([.a1]))
    }

    @Test("allLevelsUpToSelf returns correct levels for A2")
    func allLevelsUpToA2() {
        let levels = CEFRLevel.a2.allLevelsUpToSelf
        #expect(levels == Set([.a1, .a2]))
    }

    @Test("allLevelsUpToSelf returns correct levels for B1")
    func allLevelsUpToB1() {
        let levels = CEFRLevel.b1.allLevelsUpToSelf
        #expect(levels == Set([.a1, .a2, .b1]))
    }

    @Test("allLevelsUpToSelf returns correct levels for B2")
    func allLevelsUpToB2() {
        let levels = CEFRLevel.b2.allLevelsUpToSelf
        #expect(levels == Set([.a1, .a2, .b1, .b2]))
    }

    @Test("allLevelsUpToSelf returns correct levels for C1")
    func allLevelsUpToC1() {
        let levels = CEFRLevel.c1.allLevelsUpToSelf
        #expect(levels == Set([.a1, .a2, .b1, .b2, .c1]))
    }

    @Test("allLevelsUpToSelf returns all levels for C2")
    func allLevelsUpToC2() {
        let levels = CEFRLevel.c2.allLevelsUpToSelf
        #expect(levels == Set(CEFRLevel.allCases))
    }

    // MARK: - UserSettings Default Value Tests

    @Test("UserSettings defaults vocabMaxCEFRLevel to B1")
    func defaultVocabLevel() {
        let settings = UserSettings()
        #expect(settings.vocabMaxCEFRLevel == .b1)
    }

    @Test("UserSettings accepts custom vocabMaxCEFRLevel in initializer")
    func customVocabLevel() {
        let settings = UserSettings(vocabMaxCEFRLevel: .c1)
        #expect(settings.vocabMaxCEFRLevel == .c1)
    }

    // MARK: - Codable Round-Trip Tests

    @Test("UserSettings encodes and decodes vocabMaxCEFRLevel")
    func codableRoundTrip() throws {
        var settings = UserSettings()
        settings.vocabMaxCEFRLevel = .c1

        let data = try JSONEncoder().encode(settings)
        let decoded = try JSONDecoder().decode(UserSettings.self, from: data)

        #expect(decoded.vocabMaxCEFRLevel == .c1)
    }

    @Test("UserSettings preserves all fields during encode/decode")
    func codablePreservesAllFields() throws {
        var settings = UserSettings()
        settings.selectedPresetId = "test-preset"
        settings.cardsPerSession = 15
        settings.language = .english
        settings.conjugationPracticeEnabled = false
        settings.vocabularyPracticeEnabled = true
        settings.vocabMaxCEFRLevel = .b2

        let data = try JSONEncoder().encode(settings)
        let decoded = try JSONDecoder().decode(UserSettings.self, from: data)

        #expect(decoded.selectedPresetId == "test-preset")
        #expect(decoded.cardsPerSession == 15)
        #expect(decoded.language == .english)
        #expect(decoded.conjugationPracticeEnabled == false)
        #expect(decoded.vocabularyPracticeEnabled == true)
        #expect(decoded.vocabMaxCEFRLevel == .b2)
    }

    // MARK: - Migration Tests

    @Test("Decoding old settings without vocabMaxCEFRLevel uses B1 default")
    func migrationFromOldSettings() throws {
        let oldJson = """
        {
            "cardsPerSession": 15,
            "language": "pt-BR",
            "conjugationPracticeEnabled": true,
            "vocabularyPracticeEnabled": true
        }
        """
        let data = oldJson.data(using: .utf8)!
        let settings = try JSONDecoder().decode(UserSettings.self, from: data)

        #expect(settings.vocabMaxCEFRLevel == .b1)
        #expect(settings.cardsPerSession == 15)
    }

    @Test("Decoding settings with explicit A2 preserves value")
    func preservesExplicitValue() throws {
        let json = """
        {
            "cardsPerSession": 10,
            "language": "pt-BR",
            "conjugationPracticeEnabled": true,
            "vocabularyPracticeEnabled": true,
            "vocabMaxCEFRLevel": "a2"
        }
        """
        let data = json.data(using: .utf8)!
        let settings = try JSONDecoder().decode(UserSettings.self, from: data)

        #expect(settings.vocabMaxCEFRLevel == .a2)
    }

    @Test("Decoding minimal old settings uses all defaults")
    func migrationMinimalSettings() throws {
        let oldJson = "{}"
        let data = oldJson.data(using: .utf8)!
        let settings = try JSONDecoder().decode(UserSettings.self, from: data)

        #expect(settings.vocabMaxCEFRLevel == .b1)
        #expect(settings.cardsPerSession == 10)
        #expect(settings.language == .portuguese)
        #expect(settings.conjugationPracticeEnabled == true)
        #expect(settings.vocabularyPracticeEnabled == true)
    }

    @Test("Decoding handles each CEFR level correctly")
    func decodingAllCEFRLevels() throws {
        for level in CEFRLevel.allCases {
            let json = """
            {
                "cardsPerSession": 10,
                "language": "pt-BR",
                "conjugationPracticeEnabled": true,
                "vocabularyPracticeEnabled": true,
                "vocabMaxCEFRLevel": "\(level.rawValue)"
            }
            """
            let data = json.data(using: .utf8)!
            let settings = try JSONDecoder().decode(UserSettings.self, from: data)

            #expect(settings.vocabMaxCEFRLevel == level)
        }
    }
}
