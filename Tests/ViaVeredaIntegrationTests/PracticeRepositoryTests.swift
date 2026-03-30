import Testing
import Foundation
import SwiftData
@testable import ViaVeredaCore

@Suite("SwiftDataPracticeRepository Integration Tests")
struct PracticeRepositoryTests {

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

    @Test("Save and retrieve a practice record")
    func saveAndRetrieveRecord() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataPracticeRepository(modelContainer: container)

        // Create and save a record
        var record = PracticeRecord(cardId: "verb-001", cardType: .conjugation)
        record.easeFactor = 2.3
        record.interval = 5
        record.repetitions = 3
        record.personMistakeCounts = ["yo": 1, "tu": 2]

        try await repository.saveRecord(record)

        // Retrieve and verify
        let retrieved = try await repository.getRecord(for: "verb-001")
        #expect(retrieved != nil)
        #expect(retrieved?.cardId == "verb-001")
        #expect(retrieved?.cardType == .conjugation)
        #expect(retrieved?.easeFactor == 2.3)
        #expect(retrieved?.interval == 5)
        #expect(retrieved?.repetitions == 3)
        #expect(retrieved?.personMistakeCounts == ["yo": 1, "tu": 2])
    }

    @Test("Update an existing practice record")
    func updateExistingRecord() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataPracticeRepository(modelContainer: container)

        // Create and save initial record
        var record = PracticeRecord(cardId: "verb-002", cardType: .conjugation)
        record.easeFactor = 2.5
        record.interval = 1
        record.repetitions = 1

        try await repository.saveRecord(record)

        // Update the record
        record.easeFactor = 2.8
        record.interval = 6
        record.repetitions = 2
        record.personMistakeCounts = ["el": 1]

        try await repository.saveRecord(record)

        // Verify update
        let retrieved = try await repository.getRecord(for: "verb-002")
        #expect(retrieved?.easeFactor == 2.8)
        #expect(retrieved?.interval == 6)
        #expect(retrieved?.repetitions == 2)
        #expect(retrieved?.personMistakeCounts == ["el": 1])
    }

    @Test("Get all records returns saved records")
    func getAllRecords() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataPracticeRepository(modelContainer: container)

        // Save multiple records
        let record1 = PracticeRecord(cardId: "verb-001", cardType: .conjugation)
        let record2 = PracticeRecord(cardId: "verb-002", cardType: .conjugation)
        let record3 = PracticeRecord(cardId: "verb-003", cardType: .conjugation)

        try await repository.saveRecord(record1)
        try await repository.saveRecord(record2)
        try await repository.saveRecord(record3)

        // Get all records
        let allRecords = try await repository.getAllRecords()

        #expect(allRecords.count == 3)
        let cardIds = allRecords.map { $0.cardId }.sorted()
        #expect(cardIds == ["verb-001", "verb-002", "verb-003"])
    }

    @Test("Verify irregular verb ease factor is 1.8")
    func irregularVerbEaseFactor() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataPracticeRepository(modelContainer: container)

        // Create irregular verb record
        let irregularRecord = PracticeRecord(cardId: "irregular-001", cardType: .conjugation, isIrregular: true)

        try await repository.saveRecord(irregularRecord)

        let retrieved = try await repository.getRecord(for: "irregular-001")
        #expect(retrieved != nil)
        #expect(retrieved?.isIrregularVerb == true)
        #expect(retrieved?.easeFactor == 1.8)
    }

    @Test("Verify regular verb ease factor is 2.5")
    func regularVerbEaseFactor() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataPracticeRepository(modelContainer: container)

        // Create regular verb record
        let regularRecord = PracticeRecord(cardId: "regular-001", cardType: .conjugation, isIrregular: false)

        try await repository.saveRecord(regularRecord)

        let retrieved = try await repository.getRecord(for: "regular-001")
        #expect(retrieved != nil)
        #expect(retrieved?.isIrregularVerb == false)
        #expect(retrieved?.easeFactor == 2.5)
    }

    @Test("Verify person tracking fields persist")
    func personTrackingFieldsPersist() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataPracticeRepository(modelContainer: container)

        // Create record with person tracking data
        var record = PracticeRecord(cardId: "verb-track-001", cardType: .conjugation)
        record.personMistakeCounts = [
            "yo": 5,
            "tu": 3,
            "el": 1,
            "nosotros": 2,
            "ellos": 4
        ]

        try await repository.saveRecord(record)

        // Retrieve and verify
        let retrieved = try await repository.getRecord(for: "verb-track-001")
        #expect(retrieved != nil)
        #expect(retrieved?.personMistakeCounts.count == 5)
        #expect(retrieved?.personMistakeCounts["yo"] == 5)
        #expect(retrieved?.personMistakeCounts["tu"] == 3)
        #expect(retrieved?.personMistakeCounts["el"] == 1)
        #expect(retrieved?.personMistakeCounts["nosotros"] == 2)
        #expect(retrieved?.personMistakeCounts["ellos"] == 4)
    }

    @Test("Record with dates persists correctly")
    func recordWithDatesPersists() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataPracticeRepository(modelContainer: container)

        // Create record with dates
        var record = PracticeRecord(cardId: "verb-dates-001", cardType: .conjugation)
        let now = Date()
        let future = Date(timeIntervalSinceNow: 86400) // 1 day from now
        record.lastPracticedDate = now
        record.nextDueDate = future

        try await repository.saveRecord(record)

        // Retrieve and verify
        let retrieved = try await repository.getRecord(for: "verb-dates-001")
        #expect(retrieved != nil)
        #expect(retrieved?.lastPracticedDate != nil)
        #expect(retrieved?.nextDueDate != nil)

        // Allow for small timing differences (within 1 second)
        if let retrievedLastPracticed = retrieved?.lastPracticedDate {
            #expect(abs(retrievedLastPracticed.timeIntervalSince(now)) < 1.0)
        }
        if let retrievedNextDue = retrieved?.nextDueDate {
            #expect(abs(retrievedNextDue.timeIntervalSince(future)) < 1.0)
        }
    }
}
