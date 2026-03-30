import Foundation

public protocol PracticeRepository: Sendable {
    func getRecord(for cardId: String) async throws -> PracticeRecord?
    func saveRecord(_ record: PracticeRecord) async throws
    func getAllRecords() async throws -> [PracticeRecord]
}
