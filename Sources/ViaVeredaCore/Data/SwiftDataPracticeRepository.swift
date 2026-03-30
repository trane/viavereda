import Foundation
import SwiftData

public actor SwiftDataPracticeRepository: PracticeRepository {
    private let modelContext: ModelContext

    public init(modelContainer: ModelContainer) {
        self.modelContext = ModelContext(modelContainer)
    }

    public func getRecord(for cardId: String) async throws -> PracticeRecord? {
        let descriptor = FetchDescriptor<PracticeRecordEntity>(
            predicate: #Predicate { $0.cardId == cardId }
        )
        let entities = try modelContext.fetch(descriptor)
        return entities.first?.toPracticeRecord()
    }

    public func saveRecord(_ record: PracticeRecord) async throws {
        let descriptor = FetchDescriptor<PracticeRecordEntity>(
            predicate: #Predicate { $0.id == record.id }
        )
        let entities = try modelContext.fetch(descriptor)

        if let existing = entities.first {
            existing.update(from: record)
        } else {
            let newEntity = PracticeRecordEntity(from: record)
            modelContext.insert(newEntity)
        }

        try modelContext.save()
    }

    public func getAllRecords() async throws -> [PracticeRecord] {
        let descriptor = FetchDescriptor<PracticeRecordEntity>()
        let entities = try modelContext.fetch(descriptor)
        return entities.map { $0.toPracticeRecord() }
    }
}
