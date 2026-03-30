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

        // Create and save settings
        let levels: Set<CEFRLevel> = [.a1, .a2, .b1]
        let settings = UserSettings(selectedCEFRLevels: levels)

        try await repository.saveSettings(settings)

        // Retrieve and verify
        let retrieved = try await repository.getSettings()
        #expect(retrieved.selectedCEFRLevels == levels)
        #expect(retrieved.selectedCEFRLevels.count == 3)
        #expect(retrieved.selectedCEFRLevels.contains(CEFRLevel.a1))
        #expect(retrieved.selectedCEFRLevels.contains(CEFRLevel.a2))
        #expect(retrieved.selectedCEFRLevels.contains(CEFRLevel.b1))
    }

    @Test("Update existing settings")
    func updateExistingSettings() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataSettingsRepository(modelContainer: container)

        // Create and save initial settings
        let initialLevels: Set<CEFRLevel> = [.a1]
        let initialSettings = UserSettings(selectedCEFRLevels: initialLevels)

        try await repository.saveSettings(initialSettings)

        // Update settings
        let updatedLevels: Set<CEFRLevel> = [.a1, .a2, .b1, .b2]
        let updatedSettings = UserSettings(selectedCEFRLevels: updatedLevels)

        try await repository.saveSettings(updatedSettings)

        // Verify update
        let retrieved = try await repository.getSettings()
        #expect(retrieved.selectedCEFRLevels == updatedLevels)
        #expect(retrieved.selectedCEFRLevels.count == 4)
    }

    @Test("Returns default settings when none exist")
    func returnsDefaultSettings() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataSettingsRepository(modelContainer: container)

        // Try to get settings from empty repository
        let retrieved = try await repository.getSettings()

        // Default settings should contain all CEFR levels
        #expect(retrieved.selectedCEFRLevels == Set(CEFRLevel.allCases))
        #expect(retrieved.selectedCEFRLevels.count == 6)
        #expect(retrieved.selectedCEFRLevels.contains(CEFRLevel.a1))
        #expect(retrieved.selectedCEFRLevels.contains(CEFRLevel.a2))
        #expect(retrieved.selectedCEFRLevels.contains(CEFRLevel.b1))
        #expect(retrieved.selectedCEFRLevels.contains(CEFRLevel.b2))
        #expect(retrieved.selectedCEFRLevels.contains(CEFRLevel.c1))
        #expect(retrieved.selectedCEFRLevels.contains(CEFRLevel.c2))
    }

    @Test("Singleton pattern works")
    func singletonPattern() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataSettingsRepository(modelContainer: container)

        // Save first settings
        let settings1 = UserSettings(selectedCEFRLevels: [.a1])
        try await repository.saveSettings(settings1)

        // Save second settings (should update, not create new)
        let settings2 = UserSettings(selectedCEFRLevels: [CEFRLevel.b1, CEFRLevel.b2])
        try await repository.saveSettings(settings2)

        // Verify singleton behavior by retrieving - should get the updated values
        let retrieved = try await repository.getSettings()
        #expect(retrieved.selectedCEFRLevels == [CEFRLevel.b1, CEFRLevel.b2])
    }

    @Test("Set<CEFRLevel> conversion works correctly")
    func cefrLevelSetConversion() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataSettingsRepository(modelContainer: container)

        // Test with various combinations of levels
        let testCases: [Set<CEFRLevel>] = [
            [.a1],
            [.a1, .a2],
            [.b1, .b2, .c1],
            [.a1, .b1, .c1],
            Set(CEFRLevel.allCases)
        ]

        for levels in testCases {
            let settings = UserSettings(selectedCEFRLevels: levels)
            try await repository.saveSettings(settings)

            let retrieved = try await repository.getSettings()
            #expect(retrieved.selectedCEFRLevels == levels)
        }
    }

    @Test("Empty CEFR level set persists correctly")
    func emptyLevelSetPersists() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataSettingsRepository(modelContainer: container)

        // Create settings with empty level set
        let emptyLevels: Set<CEFRLevel> = []
        let settings = UserSettings(selectedCEFRLevels: emptyLevels)

        try await repository.saveSettings(settings)

        // Retrieve and verify
        let retrieved = try await repository.getSettings()
        #expect(retrieved.selectedCEFRLevels.isEmpty)
    }

    @Test("All CEFR levels can be stored")
    func allLevelsCanBeStored() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataSettingsRepository(modelContainer: container)

        // Create settings with all levels
        let allLevels = Set(CEFRLevel.allCases)
        let settings = UserSettings(selectedCEFRLevels: allLevels)

        try await repository.saveSettings(settings)

        // Retrieve and verify all levels are present
        let retrieved = try await repository.getSettings()
        #expect(retrieved.selectedCEFRLevels == allLevels)

        for level in CEFRLevel.allCases {
            #expect(retrieved.selectedCEFRLevels.contains(level))
        }
    }

    @Test("Settings persist after multiple saves")
    func persistsAfterMultipleSaves() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataSettingsRepository(modelContainer: container)

        // Save multiple times with different values
        let iterations = [
            [CEFRLevel.a1, .a2],
            [.b1],
            [.c1, .c2],
            [.a1, .b1, .c1]
        ]

        for levels in iterations {
            let settings = UserSettings(selectedCEFRLevels: Set(levels))
            try await repository.saveSettings(settings)

            let retrieved = try await repository.getSettings()
            #expect(retrieved.selectedCEFRLevels == Set(levels))
        }
    }
}
