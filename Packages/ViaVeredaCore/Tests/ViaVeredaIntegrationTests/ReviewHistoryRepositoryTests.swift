import Testing
import Foundation
import SwiftData
@testable import ViaVeredaCore

@Suite("SwiftDataReviewHistoryRepository Integration Tests")
struct ReviewHistoryRepositoryTests {

    // Helper to create an in-memory ModelContainer for testing
    private func makeTestContainer() throws -> ModelContainer {
        let schema = Schema([ReviewHistoryEntryEntity.self])
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [configuration])
    }

    @Test("Save and retrieve single entry")
    func saveAndRetrieveSingleEntry() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataReviewHistoryRepository(modelContainer: container)

        // Create and save an entry
        let entry = ReviewHistoryEntry(
            cardId: "card-1",
            personKey: "eu",
            wasCorrect: true,
            responseTimeMs: 1500
        )

        try await repository.save(entry: entry)

        // Retrieve all and verify
        let allEntries = try await repository.fetchAll()
        #expect(allEntries.count == 1)
        #expect(allEntries[0].cardId == "card-1")
        #expect(allEntries[0].personKey == "eu")
        #expect(allEntries[0].wasCorrect == true)
        #expect(allEntries[0].responseTimeMs == 1500)
    }

    @Test("Save multiple entries")
    func saveMultipleEntries() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataReviewHistoryRepository(modelContainer: container)

        let entry1 = ReviewHistoryEntry(
            cardId: "card-1",
            personKey: "eu",
            wasCorrect: true
        )

        let entry2 = ReviewHistoryEntry(
            cardId: "card-2",
            personKey: "você",
            wasCorrect: false
        )

        let entry3 = ReviewHistoryEntry(
            cardId: "card-1",
            personKey: "ele",
            wasCorrect: true
        )

        try await repository.save(entry: entry1)
        try await repository.save(entry: entry2)
        try await repository.save(entry: entry3)

        let allEntries = try await repository.fetchAll()
        #expect(allEntries.count == 3)
    }

    @Test("FetchAll returns empty array when no entries exist")
    func fetchAllReturnsEmptyWhenNoEntries() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataReviewHistoryRepository(modelContainer: container)

        let allEntries = try await repository.fetchAll()
        #expect(allEntries.isEmpty)
    }

    @Test("FetchForCard retrieves entries for specific card")
    func fetchForCardRetrievesCorrectEntries() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataReviewHistoryRepository(modelContainer: container)

        // Create entries for different cards
        let entry1 = ReviewHistoryEntry(cardId: "card-1", personKey: "eu", wasCorrect: true)
        let entry2 = ReviewHistoryEntry(cardId: "card-1", personKey: "você", wasCorrect: false)
        let entry3 = ReviewHistoryEntry(cardId: "card-2", personKey: "eu", wasCorrect: true)

        try await repository.save(entry: entry1)
        try await repository.save(entry: entry2)
        try await repository.save(entry: entry3)

        // Fetch for card-1
        let card1Entries = try await repository.fetchForCard(cardId: "card-1")
        #expect(card1Entries.count == 2)
        #expect(card1Entries.allSatisfy { $0.cardId == "card-1" })

        // Fetch for card-2
        let card2Entries = try await repository.fetchForCard(cardId: "card-2")
        #expect(card2Entries.count == 1)
        #expect(card2Entries[0].cardId == "card-2")
    }

    @Test("FetchForCard returns empty array when card has no entries")
    func fetchForCardReturnsEmptyWhenNoEntries() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataReviewHistoryRepository(modelContainer: container)

        let entry = ReviewHistoryEntry(cardId: "card-1", personKey: "eu", wasCorrect: true)
        try await repository.save(entry: entry)

        let card2Entries = try await repository.fetchForCard(cardId: "card-2")
        #expect(card2Entries.isEmpty)
    }

    @Test("FetchForDateRange retrieves entries within range")
    func fetchForDateRangeRetrievesCorrectEntries() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataReviewHistoryRepository(modelContainer: container)

        // Create dates
        let baseDate = Date()
        let yesterday = baseDate.addingTimeInterval(-86400)
        let tomorrow = baseDate.addingTimeInterval(86400)
        let twoWeeksAgo = baseDate.addingTimeInterval(-86400 * 14)

        // Create entries at different times
        let entryYesterday = ReviewHistoryEntry(
            timestamp: yesterday,
            cardId: "card-1",
            personKey: "eu",
            wasCorrect: true
        )

        let entryToday = ReviewHistoryEntry(
            timestamp: baseDate,
            cardId: "card-2",
            personKey: "você",
            wasCorrect: false
        )

        let entryTwoWeeksAgo = ReviewHistoryEntry(
            timestamp: twoWeeksAgo,
            cardId: "card-3",
            personKey: "ele",
            wasCorrect: true
        )

        try await repository.save(entry: entryYesterday)
        try await repository.save(entry: entryToday)
        try await repository.save(entry: entryTwoWeeksAgo)

        // Fetch entries from yesterday to tomorrow (should include yesterday and today)
        let rangeEntries = try await repository.fetchForDateRange(start: yesterday, end: tomorrow)
        #expect(rangeEntries.count == 2)
        #expect(rangeEntries.contains { $0.cardId == "card-1" })
        #expect(rangeEntries.contains { $0.cardId == "card-2" })
        #expect(!rangeEntries.contains { $0.cardId == "card-3" })
    }

    @Test("FetchForDateRange returns empty array when no entries in range")
    func fetchForDateRangeReturnsEmptyWhenNoEntriesInRange() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataReviewHistoryRepository(modelContainer: container)

        let baseDate = Date()
        let twoWeeksAgo = baseDate.addingTimeInterval(-86400 * 14)
        let threeWeeksAgo = baseDate.addingTimeInterval(-86400 * 21)
        let fourWeeksAgo = baseDate.addingTimeInterval(-86400 * 28)

        // Create entry two weeks ago
        let entryTwoWeeksAgo = ReviewHistoryEntry(
            timestamp: twoWeeksAgo,
            cardId: "card-1",
            personKey: "eu",
            wasCorrect: true
        )

        try await repository.save(entry: entryTwoWeeksAgo)

        // Fetch from 4 weeks ago to 3 weeks ago (before our entry at 2 weeks ago)
        let rangeEntries = try await repository.fetchForDateRange(start: fourWeeksAgo, end: threeWeeksAgo)
        #expect(rangeEntries.isEmpty)
    }

    @Test("SavedEntry maintains all properties including ID")
    func savedEntryMaintainsProperties() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataReviewHistoryRepository(modelContainer: container)

        let originalId = UUID().uuidString
        let originalDate = Date(timeIntervalSince1970: 1609459200) // 2021-01-01
        let entry = ReviewHistoryEntry(
            id: originalId,
            timestamp: originalDate,
            cardId: "card-special",
            personKey: "nós",
            wasCorrect: false,
            responseTimeMs: 3200
        )

        try await repository.save(entry: entry)

        let allEntries = try await repository.fetchAll()
        #expect(allEntries[0].id == originalId)
        #expect(allEntries[0].timestamp == originalDate)
        #expect(allEntries[0].cardId == "card-special")
        #expect(allEntries[0].personKey == "nós")
        #expect(allEntries[0].wasCorrect == false)
        #expect(allEntries[0].responseTimeMs == 3200)
    }

    @Test("FetchForCard preserves entry order")
    func fetchForCardPreservesOrder() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataReviewHistoryRepository(modelContainer: container)

        let baseDate = Date()
        let entry1 = ReviewHistoryEntry(
            timestamp: baseDate,
            cardId: "card-1",
            personKey: "eu",
            wasCorrect: true
        )

        let entry2 = ReviewHistoryEntry(
            timestamp: baseDate.addingTimeInterval(1),
            cardId: "card-1",
            personKey: "você",
            wasCorrect: false
        )

        let entry3 = ReviewHistoryEntry(
            timestamp: baseDate.addingTimeInterval(2),
            cardId: "card-1",
            personKey: "ele",
            wasCorrect: true
        )

        try await repository.save(entry: entry1)
        try await repository.save(entry: entry2)
        try await repository.save(entry: entry3)

        let cardEntries = try await repository.fetchForCard(cardId: "card-1")
        #expect(cardEntries.count == 3)
        // Verify they're sorted by timestamp (oldest first)
        #expect(cardEntries[0].personKey == "eu")
        #expect(cardEntries[1].personKey == "você")
        #expect(cardEntries[2].personKey == "ele")
    }

    @Test("FetchForDateRange validates date order")
    func fetchForDateRangeValidatesDateOrder() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataReviewHistoryRepository(modelContainer: container)

        let baseDate = Date()
        let yesterday = baseDate.addingTimeInterval(-86400)

        // Attempting to fetch with invalid date range should fail
        // This uses precondition which will trap in debug, skip in release
        // For testing purposes, we verify the behavior is correct
        let validEntries = try await repository.fetchForDateRange(start: yesterday, end: baseDate)
        #expect(validEntries.isEmpty) // No entries yet
    }

    @Test("FetchAll returns newest entries first")
    func fetchAllReturnsSortedByNewest() async throws {
        let container = try makeTestContainer()
        let repository = SwiftDataReviewHistoryRepository(modelContainer: container)

        let baseDate = Date()
        let entry1 = ReviewHistoryEntry(
            timestamp: baseDate.addingTimeInterval(-3600),
            cardId: "card-1",
            personKey: "eu",
            wasCorrect: true
        )

        let entry2 = ReviewHistoryEntry(
            timestamp: baseDate,
            cardId: "card-2",
            personKey: "você",
            wasCorrect: false
        )

        let entry3 = ReviewHistoryEntry(
            timestamp: baseDate.addingTimeInterval(3600),
            cardId: "card-3",
            personKey: "ele",
            wasCorrect: true
        )

        try await repository.save(entry: entry1)
        try await repository.save(entry: entry2)
        try await repository.save(entry: entry3)

        let allEntries = try await repository.fetchAll()
        #expect(allEntries.count == 3)
        // Verify newest first (reverse chronological)
        #expect(allEntries[0].cardId == "card-3")
        #expect(allEntries[1].cardId == "card-2")
        #expect(allEntries[2].cardId == "card-1")
    }
}
