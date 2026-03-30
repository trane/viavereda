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
        let totalStart = CFAbsoluteTimeGetCurrent()

        // 1. SwiftData fetch
        let fetchStart = CFAbsoluteTimeGetCurrent()
        let descriptor = FetchDescriptor<PracticeRecordEntity>()
        let entities = try modelContext.fetch(descriptor)
        let fetchTime = (CFAbsoluteTimeGetCurrent() - fetchStart) * 1000
        print("⏱️ [PracticeRepository] SwiftData fetch: \(String(format: "%.2f", fetchTime))ms (\(entities.count) entities)")

        // 2. Map to domain objects
        let mapStart = CFAbsoluteTimeGetCurrent()
        let records = entities.map { $0.toPracticeRecord() }
        let mapTime = (CFAbsoluteTimeGetCurrent() - mapStart) * 1000
        print("⏱️ [PracticeRepository] Entity mapping: \(String(format: "%.2f", mapTime))ms")

        let totalTime = (CFAbsoluteTimeGetCurrent() - totalStart) * 1000
        print("⏱️ [PracticeRepository] TOTAL getAllRecords: \(String(format: "%.2f", totalTime))ms")

        return records
    }
}
