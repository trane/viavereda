import Testing
import Foundation
import SwiftData
@testable import ViaVeredaCore

@Suite("ReviewHistoryEntryEntity Tests")
struct ReviewHistoryEntryEntityTests {

    @Test("Converts from ReviewHistoryEntry")
    func fromReviewHistoryEntry() {
        let timestamp = Date()
        let entry = ReviewHistoryEntry(
            id: "test-001",
            timestamp: timestamp,
            cardId: "card-001",
            personKey: "eu",
            wasCorrect: true,
            responseTimeMs: 1500
        )

        let entity = ReviewHistoryEntryEntity(from: entry)

        #expect(entity.id == "test-001")
        #expect(entity.timestamp == timestamp)
        #expect(entity.cardId == "card-001")
        #expect(entity.personKey == "eu")
        #expect(entity.wasCorrect == true)
        #expect(entity.responseTimeMs == 1500)
    }

    @Test("Converts to ReviewHistoryEntry")
    func toReviewHistoryEntry() {
        let timestamp = Date()
        let entry = ReviewHistoryEntry(
            id: "test-001",
            timestamp: timestamp,
            cardId: "card-001",
            personKey: "nos",
            wasCorrect: false,
            responseTimeMs: 2000
        )
        let entity = ReviewHistoryEntryEntity(from: entry)

        let converted = entity.toReviewHistoryEntry()

        #expect(converted.id == "test-001")
        #expect(converted.timestamp == timestamp)
        #expect(converted.cardId == "card-001")
        #expect(converted.personKey == "nos")
        #expect(converted.wasCorrect == false)
        #expect(converted.responseTimeMs == 2000)
    }

    @Test("Handles nil responseTimeMs")
    func handlesNilResponseTime() {
        let entry = ReviewHistoryEntry(
            cardId: "card-001",
            personKey: "eu",
            wasCorrect: true
        )

        let entity = ReviewHistoryEntryEntity(from: entry)
        let converted = entity.toReviewHistoryEntry()

        #expect(entity.responseTimeMs == nil)
        #expect(converted.responseTimeMs == nil)
    }

    @Test("Updates from ReviewHistoryEntry")
    func updatesFromEntry() {
        let originalEntry = ReviewHistoryEntry(
            id: "test-001",
            cardId: "card-001",
            personKey: "eu",
            wasCorrect: true,
            responseTimeMs: 1000
        )
        let entity = ReviewHistoryEntryEntity(from: originalEntry)

        let updatedEntry = ReviewHistoryEntry(
            id: "test-001",
            cardId: "card-002",
            personKey: "nos",
            wasCorrect: false,
            responseTimeMs: 2500
        )
        entity.update(from: updatedEntry)

        #expect(entity.cardId == "card-002")
        #expect(entity.personKey == "nos")
        #expect(entity.wasCorrect == false)
        #expect(entity.responseTimeMs == 2500)
    }
}
