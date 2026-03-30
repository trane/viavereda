import Foundation
import SwiftData

/// Protocol for managing review history storage and retrieval
public protocol ReviewHistoryRepository: Sendable {
    /// Save a review history entry
    func save(entry: ReviewHistoryEntry) async throws

    /// Fetch all review history entries
    func fetchAll() async throws -> [ReviewHistoryEntry]

    /// Fetch review history entries for a specific card
    func fetchForCard(cardId: String) async throws -> [ReviewHistoryEntry]

    /// Fetch review history entries within a date range (inclusive)
    func fetchForDateRange(start: Date, end: Date) async throws -> [ReviewHistoryEntry]
}

/// SwiftData implementation of ReviewHistoryRepository
@ModelActor
public actor SwiftDataReviewHistoryRepository: ReviewHistoryRepository {
    /// Save a review history entry
    public func save(entry: ReviewHistoryEntry) async throws {
        let entity = ReviewHistoryEntryEntity(from: entry)
        modelContext.insert(entity)
        try modelContext.save()
    }

    /// Fetch all review history entries sorted by timestamp (newest first)
    public func fetchAll() async throws -> [ReviewHistoryEntry] {
        let descriptor = FetchDescriptor<ReviewHistoryEntryEntity>(
            sortBy: [SortDescriptor(\.timestamp, order: .reverse)]
        )
        let entities = try modelContext.fetch(descriptor)
        return entities.map { $0.toReviewHistoryEntry() }
    }

    /// Fetch review history entries for a specific card sorted by timestamp (oldest first)
    public func fetchForCard(cardId: String) async throws -> [ReviewHistoryEntry] {
        let descriptor = FetchDescriptor<ReviewHistoryEntryEntity>(
            predicate: #Predicate { $0.cardId == cardId },
            sortBy: [SortDescriptor(\.timestamp, order: .forward)]
        )
        let entities = try modelContext.fetch(descriptor)
        return entities.map { $0.toReviewHistoryEntry() }
    }

    /// Fetch review history entries within a date range (inclusive), sorted by timestamp (oldest first)
    public func fetchForDateRange(start: Date, end: Date) async throws -> [ReviewHistoryEntry] {
        precondition(start <= end, "start date must be before or equal to end date")
        let descriptor = FetchDescriptor<ReviewHistoryEntryEntity>(
            predicate: #Predicate { $0.timestamp >= start && $0.timestamp <= end },
            sortBy: [SortDescriptor(\.timestamp, order: .forward)]
        )
        let entities = try modelContext.fetch(descriptor)
        return entities.map { $0.toReviewHistoryEntry() }
    }
}
