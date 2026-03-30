import Testing
import Foundation
@testable import ViaVeredaCore

@Suite("ReviewHistoryEntry Tests")
struct ReviewHistoryEntryTests {

    @Test("Creates with required fields")
    func createsWithRequiredFields() {
        let entry = ReviewHistoryEntry(
            cardId: "card-001",
            personKey: "eu",
            wasCorrect: true
        )

        #expect(entry.cardId == "card-001")
        #expect(entry.personKey == "eu")
        #expect(entry.wasCorrect == true)
        #expect(entry.responseTimeMs == nil)
        #expect(!entry.id.isEmpty)
    }

    @Test("Creates with all fields")
    func createsWithAllFields() {
        let timestamp = Date()
        let entry = ReviewHistoryEntry(
            id: "test-id",
            timestamp: timestamp,
            cardId: "card-002",
            personKey: "nos",
            wasCorrect: false,
            responseTimeMs: 1500
        )

        #expect(entry.id == "test-id")
        #expect(entry.timestamp == timestamp)
        #expect(entry.cardId == "card-002")
        #expect(entry.personKey == "nos")
        #expect(entry.wasCorrect == false)
        #expect(entry.responseTimeMs == 1500)
    }

    @Test("Is Identifiable")
    func isIdentifiable() {
        let entry = ReviewHistoryEntry(
            id: "unique-id",
            cardId: "card-001",
            personKey: "eu",
            wasCorrect: true
        )

        #expect(entry.id == "unique-id")
    }

    @Test("Is Equatable")
    func isEquatable() {
        let timestamp = Date()
        let entry1 = ReviewHistoryEntry(
            id: "same-id",
            timestamp: timestamp,
            cardId: "card-001",
            personKey: "eu",
            wasCorrect: true,
            responseTimeMs: 1000
        )
        let entry2 = ReviewHistoryEntry(
            id: "same-id",
            timestamp: timestamp,
            cardId: "card-001",
            personKey: "eu",
            wasCorrect: true,
            responseTimeMs: 1000
        )

        #expect(entry1 == entry2)
    }

    @Test("Is Codable")
    func isCodable() throws {
        let timestamp = Date()
        let entry = ReviewHistoryEntry(
            id: "test-id",
            timestamp: timestamp,
            cardId: "card-001",
            personKey: "voce_ele_ela",
            wasCorrect: true,
            responseTimeMs: 2500
        )

        let encoder = JSONEncoder()
        let data = try encoder.encode(entry)

        let decoder = JSONDecoder()
        let decoded = try decoder.decode(ReviewHistoryEntry.self, from: data)

        #expect(decoded == entry)
    }

    @Test("Encodes and decodes nil responseTimeMs")
    func handlesNilResponseTime() throws {
        let entry = ReviewHistoryEntry(
            cardId: "card-001",
            personKey: "eu",
            wasCorrect: false
        )

        let encoder = JSONEncoder()
        let data = try encoder.encode(entry)

        let decoder = JSONDecoder()
        let decoded = try decoder.decode(ReviewHistoryEntry.self, from: data)

        #expect(decoded.responseTimeMs == nil)
    }
}
