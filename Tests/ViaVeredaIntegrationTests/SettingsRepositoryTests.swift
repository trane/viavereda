import Testing
import Foundation
import SwiftData
@testable import ViaVeredaCore

@Suite("SwiftDataSettingsRepository Integration Tests")
struct SettingsRepositoryTests {

    // Helper to create an in-memory ModelContainer for testing
    private func makeTestContainer() throws -> ModelContainer {
        let schema = Schema([
            PracticeRecordEntity.self,
            CachedStatsEntity.self,
            UserSettingsEntity.self
        ])
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [configuration])
    }

    @Test("Save and retrieve settings")
    func saveAndRetrieveSettings() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataSettingsRepository(modelContainer: container)

        // Create and save settings with a preset
        let settings = UserSettings(selectedPresetId: "preset-a1")

        try await repository.saveSettings(settings)

        // Retrieve and verify
        let retrieved = try await repository.getSettings()
        #expect(retrieved.selectedPresetId == "preset-a1")
    }

    @Test("Update existing settings")
    func updateExistingSettings() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataSettingsRepository(modelContainer: container)

        // Create and save initial settings
        let initialSettings = UserSettings(selectedPresetId: "preset-a1", cardsPerSession: 12)

        try await repository.saveSettings(initialSettings)

        // Update settings
        let updatedSettings = UserSettings(
            selectedPresetId: "preset-b2",
            cardsPerSession: 18,
            language: .english
        )

        try await repository.saveSettings(updatedSettings)

        // Verify update
        let retrieved = try await repository.getSettings()
        #expect(retrieved.selectedPresetId == "preset-b2")
        #expect(retrieved.cardsPerSession == 18)
        #expect(retrieved.language == .english)
    }

    @Test("Returns default settings when none exist")
    func returnsDefaultSettings() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataSettingsRepository(modelContainer: container)

        // Try to get settings from empty repository
        let retrieved = try await repository.getSettings()

        // Default settings should have no selected preset and default preferences
        #expect(retrieved.selectedPresetId == nil)
        #expect(retrieved.cardsPerSession == 10)
        #expect(retrieved.language == .portuguese)
    }

    @Test("Singleton pattern works")
    func singletonPattern() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataSettingsRepository(modelContainer: container)

        // Save first settings
        let settings1 = UserSettings(selectedPresetId: "preset-a1")
        try await repository.saveSettings(settings1)

        // Save second settings (should update, not create new)
        let settings2 = UserSettings(selectedPresetId: "preset-bundle")
        try await repository.saveSettings(settings2)

        // Verify singleton behavior by retrieving - should get the updated values
        let retrieved = try await repository.getSettings()
        #expect(retrieved.selectedPresetId == "preset-bundle")
    }

    @Test("Clearing selected preset persists correctly")
    func clearingSelectedPresetPersists() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataSettingsRepository(modelContainer: container)

        // Save with a preset selection
        let presetSettings = UserSettings(selectedPresetId: "preset-a2")
        try await repository.saveSettings(presetSettings)

        // Clear selection and persist again
        let clearedSettings = UserSettings(selectedPresetId: nil)
        try await repository.saveSettings(clearedSettings)

        let retrieved = try await repository.getSettings()
        #expect(retrieved.selectedPresetId == nil)
    }

    @Test("Nil selected preset persists correctly")
    func nilSelectedPresetPersists() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataSettingsRepository(modelContainer: container)

        // Create settings with no preset selection
        let settings = UserSettings(selectedPresetId: nil)

        try await repository.saveSettings(settings)

        // Retrieve and verify
        let retrieved = try await repository.getSettings()
        #expect(retrieved.selectedPresetId == nil)
    }

    @Test("Preset identifier persists correctly")
    func presetIdentifierPersists() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataSettingsRepository(modelContainer: container)

        // Create settings with a preset selection
        let settings = UserSettings(selectedPresetId: "preset-full")

        try await repository.saveSettings(settings)

        // Retrieve and verify preset persists
        let retrieved = try await repository.getSettings()
        #expect(retrieved.selectedPresetId == "preset-full")
    }

    @Test("Save and retrieve cardsPerSession")
    func saveAndRetrieveCardsPerSession() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataSettingsRepository(modelContainer: container)

        // Create and save settings with custom cardsPerSession
        let settings = UserSettings(cardsPerSession: 25)

        try await repository.saveSettings(settings)

        // Retrieve and verify
        let retrieved = try await repository.getSettings()
        #expect(retrieved.cardsPerSession == 25)
    }

    @Test("Default cardsPerSession is 10")
    func defaultCardsPerSession() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataSettingsRepository(modelContainer: container)

        // Get default settings
        let retrieved = try await repository.getSettings()
        #expect(retrieved.cardsPerSession == 10)
    }

    @Test("Save and retrieve language setting")
    func saveAndRetrieveLanguage() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataSettingsRepository(modelContainer: container)

        // Test English
        let enSettings = UserSettings(language: .english)
        try await repository.saveSettings(enSettings)
        let retrievedEn = try await repository.getSettings()
        #expect(retrievedEn.language == .english)

        // Test Portuguese
        let ptSettings = UserSettings(language: .portuguese)
        try await repository.saveSettings(ptSettings)
        let retrievedPt = try await repository.getSettings()
        #expect(retrievedPt.language == .portuguese)
    }

    @Test("Default language is Portuguese")
    func defaultLanguage() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataSettingsRepository(modelContainer: container)

        // Get default settings
        let retrieved = try await repository.getSettings()
        #expect(retrieved.language == .portuguese)
    }
}
