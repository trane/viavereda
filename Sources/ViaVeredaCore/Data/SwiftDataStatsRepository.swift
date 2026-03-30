import Foundation
import SwiftData

public actor SwiftDataStatsRepository: StatsRepository {
    private let modelContext: ModelContext

    public init(modelContainer: ModelContainer) {
        self.modelContext = ModelContext(modelContainer)
    }

    public func getStats() async throws -> CachedStats? {
        let descriptor = FetchDescriptor<CachedStatsEntity>(
            predicate: #Predicate { $0.id == "singleton" }
        )
        let entities = try modelContext.fetch(descriptor)
        return entities.first?.toCachedStats()
    }

    public func saveStats(_ stats: CachedStats) async throws {
        let descriptor = FetchDescriptor<CachedStatsEntity>(
            predicate: #Predicate { $0.id == "singleton" }
        )
        let entities = try modelContext.fetch(descriptor)

        if let existing = entities.first {
            existing.update(from: stats)
        } else {
            let newEntity = CachedStatsEntity(from: stats)
            modelContext.insert(newEntity)
        }

        try modelContext.save()
    }
}
