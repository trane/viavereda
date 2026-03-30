import Testing
@testable import ViaVeredaCore

struct MockCard: Card {
    let id: String
    let cardType: CardType
    let cefrLevel: CEFRLevel
}

@Suite("Card Protocol Tests")
struct CardTests {

    @Test("Card has required properties")
    func cardProperties() {
        let card = MockCard(
            id: "test-001",
            cardType: .conjugation,
            cefrLevel: .a1
        )

        #expect(card.id == "test-001")
        #expect(card.cardType == .conjugation)
        #expect(card.cefrLevel == .a1)
    }

    @Test("CardType enum exists")
    func cardTypeExists() {
        let type = CardType.conjugation
        #expect(type.rawValue == "conjugation")
    }
}
