import Testing
import Foundation
import SwiftData
@testable import ViaVeredaCore

@Suite("SwiftDataStatsRepository Integration Tests")
struct StatsRepositoryTests {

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

    @Test("Save and retrieve stats")
    func saveAndRetrieveStats() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataStatsRepository(modelContainer: container)

        // Create and save stats
        let now = Date()
        let stats = CachedStats(
            currentStreak: 5,
            lastPracticeDate: now,
            tenseMastery: ["present": 0.85, "preterite": 0.60],
            weakVerbIds: ["verb-001", "verb-002", "verb-003"],
            lastUpdated: now
        )

        try await repository.saveStats(stats)

        // Retrieve and verify
        let retrieved = try await repository.getStats()
        #expect(retrieved != nil)
        #expect(retrieved?.currentStreak == 5)
        #expect(retrieved?.lastPracticeDate != nil)
        #expect(retrieved?.tenseMastery["present"] == 0.85)
        #expect(retrieved?.tenseMastery["preterite"] == 0.60)
        #expect(retrieved?.weakVerbIds == ["verb-001", "verb-002", "verb-003"])
        #expect(retrieved?.lastUpdated != nil)

        // Verify date accuracy (within 1 second)
        if let retrievedDate = retrieved?.lastPracticeDate {
            #expect(abs(retrievedDate.timeIntervalSince(now)) < 1.0)
        }
    }

    @Test("Update existing stats")
    func updateExistingStats() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataStatsRepository(modelContainer: container)

        // Create and save initial stats
        let initialStats = CachedStats(
            currentStreak: 3,
            lastPracticeDate: Date(),
            tenseMastery: ["present": 0.70],
            weakVerbIds: ["verb-001"],
            lastUpdated: Date()
        )

        try await repository.saveStats(initialStats)

        // Update stats
        let updatedDate = Date(timeIntervalSinceNow: 3600) // 1 hour later
        let updatedStats = CachedStats(
            currentStreak: 4,
            lastPracticeDate: updatedDate,
            tenseMastery: ["present": 0.75, "preterite": 0.55],
            weakVerbIds: ["verb-001", "verb-002"],
            lastUpdated: updatedDate
        )

        try await repository.saveStats(updatedStats)

        // Verify update
        let retrieved = try await repository.getStats()
        #expect(retrieved?.currentStreak == 4)
        #expect(retrieved?.tenseMastery.count == 2)
        #expect(retrieved?.tenseMastery["present"] == 0.75)
        #expect(retrieved?.tenseMastery["preterite"] == 0.55)
        #expect(retrieved?.weakVerbIds.count == 2)
        #expect(retrieved?.weakVerbIds == ["verb-001", "verb-002"])
    }

    @Test("Singleton pattern works - only one stats entity")
    func singletonPattern() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataStatsRepository(modelContainer: container)

        // Save first stats
        let stats1 = CachedStats(
            currentStreak: 1,
            lastPracticeDate: Date(),
            tenseMastery: ["present": 0.50],
            weakVerbIds: ["verb-001"],
            lastUpdated: Date()
        )
        try await repository.saveStats(stats1)

        // Save second stats (should update, not create new)
        let stats2 = CachedStats(
            currentStreak: 2,
            lastPracticeDate: Date(),
            tenseMastery: ["present": 0.60],
            weakVerbIds: ["verb-002"],
            lastUpdated: Date()
        )
        try await repository.saveStats(stats2)

        // Verify singleton behavior by retrieving - should get the updated values
        let retrieved = try await repository.getStats()
        #expect(retrieved?.currentStreak == 2)
        #expect(retrieved?.tenseMastery["present"] == 0.60)
        #expect(retrieved?.weakVerbIds == ["verb-002"])
    }

    @Test("All fields persist correctly")
    func allFieldsPersist() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataStatsRepository(modelContainer: container)

        // Create comprehensive stats
        let now = Date()
        let stats = CachedStats(
            currentStreak: 10,
            lastPracticeDate: now,
            tenseMastery: [
                "present": 0.95,
                "preterite": 0.80,
                "imperfect": 0.75,
                "future": 0.60,
                "conditional": 0.55
            ],
            weakVerbIds: [
                "verb-001", "verb-002", "verb-003", "verb-004", "verb-005",
                "verb-006", "verb-007", "verb-008", "verb-009", "verb-010"
            ],
            lastUpdated: now
        )

        try await repository.saveStats(stats)

        // Retrieve and verify all fields
        let retrieved = try await repository.getStats()
        #expect(retrieved != nil)
        #expect(retrieved?.currentStreak == 10)
        #expect(retrieved?.tenseMastery.count == 5)
        #expect(retrieved?.tenseMastery["present"] == 0.95)
        #expect(retrieved?.tenseMastery["preterite"] == 0.80)
        #expect(retrieved?.tenseMastery["imperfect"] == 0.75)
        #expect(retrieved?.tenseMastery["future"] == 0.60)
        #expect(retrieved?.tenseMastery["conditional"] == 0.55)
        #expect(retrieved?.weakVerbIds.count == 10)
        #expect(retrieved?.weakVerbIds == [
            "verb-001", "verb-002", "verb-003", "verb-004", "verb-005",
            "verb-006", "verb-007", "verb-008", "verb-009", "verb-010"
        ])
    }

    @Test("Returns nil when no stats exist")
    func returnsNilWhenNoStats() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataStatsRepository(modelContainer: container)

        // Try to get stats from empty repository
        let retrieved = try await repository.getStats()
        #expect(retrieved == nil)
    }

    @Test("Empty collections persist correctly")
    func emptyCollectionsPersist() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataStatsRepository(modelContainer: container)

        // Create stats with empty collections
        let stats = CachedStats(
            currentStreak: 0,
            lastPracticeDate: nil,
            tenseMastery: [:],
            weakVerbIds: [],
            lastUpdated: Date()
        )

        try await repository.saveStats(stats)

        // Retrieve and verify
        let retrieved = try await repository.getStats()
        #expect(retrieved != nil)
        #expect(retrieved?.currentStreak == 0)
        #expect(retrieved?.lastPracticeDate == nil)
        #expect(retrieved?.tenseMastery.isEmpty == true)
        #expect(retrieved?.weakVerbIds.isEmpty == true)
    }
}
