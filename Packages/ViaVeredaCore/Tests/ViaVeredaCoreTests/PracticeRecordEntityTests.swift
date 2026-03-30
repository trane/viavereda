import Testing
import Foundation
import SwiftData
@testable import ViaVeredaCore

@Suite("PracticeRecordEntity Tests")
struct PracticeRecordEntityTests {

    @Test("Converts from PracticeRecord")
    func fromPracticeRecord() {
        var record = PracticeRecord(cardId: "test-001", cardType: .conjugation)
        record.easeFactor = 2.7
        record.interval = 6
        record.repetitions = 2

        let entity = PracticeRecordEntity(from: record)

        #expect(entity.cardId == "test-001")
        #expect(entity.cardTypeRaw == "conjugation")
        #expect(entity.easeFactor == 2.7)
        #expect(entity.interval == 6)
        #expect(entity.repetitions == 2)
    }

    @Test("Converts to PracticeRecord")
    func toPracticeRecord() {
        let entity = PracticeRecordEntity(from: PracticeRecord(cardId: "test-001", cardType: .conjugation))
        entity.easeFactor = 2.8
        entity.interval = 10

        let record = entity.toPracticeRecord()

        #expect(record.cardId == "test-001")
        #expect(record.cardType == .conjugation)
        #expect(record.easeFactor == 2.8)
        #expect(record.interval == 10)
    }
}
