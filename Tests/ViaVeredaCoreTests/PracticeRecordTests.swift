import Testing
import Foundation
@testable import ViaVeredaCore

@Suite("PracticeRecord Tests")
struct PracticeRecordTests {

    @Test("New record has default SM-2 values")
    func newRecordDefaults() {
        let record = PracticeRecord(cardId: "test-001", cardType: .conjugation)

        #expect(record.easeFactor == 2.5)
        #expect(record.interval == 0)
        #expect(record.repetitions == 0)
        #expect(record.nextDueDate == nil)
    }

    @Test("Record tracks card reference")
    func tracksCardReference() {
        let record = PracticeRecord(cardId: "falar-presente-001", cardType: .conjugation)

        #expect(record.cardId == "falar-presente-001")
        #expect(record.cardType == .conjugation)
    }

    @Test("isDue returns true when nextDueDate is nil")
    func isDueWhenNil() {
        let record = PracticeRecord(cardId: "test-001", cardType: .conjugation)
        #expect(record.isDue == true)
    }

    @Test("isDue returns true when nextDueDate is in the past")
    func isDueWhenPast() {
        var record = PracticeRecord(cardId: "test-001", cardType: .conjugation)
        record.nextDueDate = Date().addingTimeInterval(-86400) // yesterday
        #expect(record.isDue == true)
    }

    @Test("isDue returns false when nextDueDate is in the future")
    func notDueWhenFuture() {
        var record = PracticeRecord(cardId: "test-001", cardType: .conjugation)
        record.nextDueDate = Date().addingTimeInterval(86400) // tomorrow
        #expect(record.isDue == false)
    }
}
