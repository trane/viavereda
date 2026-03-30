import Foundation
import SwiftData

@ModelActor
public actor SwiftDataPracticeRepository: PracticeRepository {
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
