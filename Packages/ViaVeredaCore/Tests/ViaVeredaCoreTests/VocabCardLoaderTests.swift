import Testing
import Foundation
@testable import ViaVeredaCore

@Suite("VocabCardLoader Tests")
struct VocabCardLoaderTests {

    @Test("Loads vocab cards from JSON data")
    func loadFromData() throws {
        let json = """
        {
          "version": "1.0",
          "metadata": {
            "generated": "2026-01-14T00:00:00.000Z",
            "cardCount": 2,
            "uniqueWords": 2
          },
          "cards": [
            {
              "id": "vocab-casa-f-A1",
              "baseWord": "casa",
              "gender": "feminine",
              "cefrLevel": "A1",
              "meanings": [
                {
                  "english": "home",
                  "cefrLevel": "A1"
                },
                {
                  "english": "house",
                  "cefrLevel": "A1"
                }
              ]
            },
            {
              "id": "vocab-carro-m-A1",
              "baseWord": "carro",
              "gender": "masculine",
              "cefrLevel": "A1",
              "meanings": [
                {
                  "english": "car",
                  "cefrLevel": "A1"
                }
              ]
            }
          ]
        }
        """.data(using: .utf8)!

        let cards = try VocabCardLoader.loadVocabCards(from: json)

        #expect(cards.count == 2)

        // Check first card (casa)
        let casa = cards[0]
        #expect(casa.id == "vocab-casa-f-A1")
        #expect(casa.baseWord == "casa")
        #expect(casa.gender == .feminine)
        #expect(casa.cefrLevel == .a1)
        #expect(casa.meanings.count == 2)
        #expect(casa.meanings[0].english == "home")
        #expect(casa.meanings[1].english == "house")
        #expect(casa.portuguese == "a casa")

        // Check second card (carro)
        let carro = cards[1]
        #expect(carro.id == "vocab-carro-m-A1")
        #expect(carro.baseWord == "carro")
        #expect(carro.gender == .masculine)
        #expect(carro.cefrLevel == .a1)
        #expect(carro.portuguese == "o carro")
    }

    @Test("Throws error for invalid JSON")
    func invalidJSON() {
        let badJSON = "not valid json".data(using: .utf8)!

        #expect(throws: VocabCardLoaderError.self) {
            try VocabCardLoader.loadVocabCards(from: badJSON)
        }
    }

    @Test("Handles uppercase CEFR levels in JSON")
    func handleUppercaseCEFRLevel() throws {
        let json = """
        {
          "version": "1.0",
          "metadata": {
            "generated": "2026-01-14T00:00:00.000Z",
            "cardCount": 1,
            "uniqueWords": 1
          },
          "cards": [
            {
              "id": "vocab-banco-m-B1",
              "baseWord": "banco",
              "gender": "masculine",
              "cefrLevel": "B1",
              "meanings": [
                {
                  "english": "bank",
                  "cefrLevel": "B1"
                }
              ]
            }
          ]
        }
        """.data(using: .utf8)!

        let cards = try VocabCardLoader.loadVocabCards(from: json)

        #expect(cards.count == 1)
        #expect(cards[0].cefrLevel == .b1)
        #expect(cards[0].meanings[0].cefrLevel == .b1)
    }

    @Test("Filters out cards with invalid gender")
    func filterInvalidGender() throws {
        let json = """
        {
          "version": "1.0",
          "metadata": {
            "generated": "2026-01-14T00:00:00.000Z",
            "cardCount": 2,
            "uniqueWords": 2
          },
          "cards": [
            {
              "id": "vocab-valid-m-A1",
              "baseWord": "valid",
              "gender": "masculine",
              "cefrLevel": "A1",
              "meanings": [{ "english": "valid", "cefrLevel": "A1" }]
            },
            {
              "id": "vocab-invalid-x-A1",
              "baseWord": "invalid",
              "gender": "neuter",
              "cefrLevel": "A1",
              "meanings": [{ "english": "invalid", "cefrLevel": "A1" }]
            }
          ]
        }
        """.data(using: .utf8)!

        let cards = try VocabCardLoader.loadVocabCards(from: json)

        #expect(cards.count == 1)
        #expect(cards[0].id == "vocab-valid-m-A1")
    }

    @Test("Filters out cards with invalid CEFR level")
    func filterInvalidCEFRLevel() throws {
        let json = """
        {
          "version": "1.0",
          "metadata": {
            "generated": "2026-01-14T00:00:00.000Z",
            "cardCount": 2,
            "uniqueWords": 2
          },
          "cards": [
            {
              "id": "vocab-valid-m-A1",
              "baseWord": "valid",
              "gender": "masculine",
              "cefrLevel": "A1",
              "meanings": [{ "english": "valid", "cefrLevel": "A1" }]
            },
            {
              "id": "vocab-invalid-m-X9",
              "baseWord": "invalid",
              "gender": "masculine",
              "cefrLevel": "X9",
              "meanings": [{ "english": "invalid", "cefrLevel": "A1" }]
            }
          ]
        }
        """.data(using: .utf8)!

        let cards = try VocabCardLoader.loadVocabCards(from: json)

        #expect(cards.count == 1)
        #expect(cards[0].id == "vocab-valid-m-A1")
    }

    @Test("Filters out meanings with invalid CEFR level but keeps valid ones")
    func filterInvalidMeaningCEFRLevel() throws {
        let json = """
        {
          "version": "1.0",
          "metadata": {
            "generated": "2026-01-14T00:00:00.000Z",
            "cardCount": 1,
            "uniqueWords": 1
          },
          "cards": [
            {
              "id": "vocab-test-m-A1",
              "baseWord": "test",
              "gender": "masculine",
              "cefrLevel": "A1",
              "meanings": [
                { "english": "valid meaning", "cefrLevel": "A1" },
                { "english": "invalid meaning", "cefrLevel": "X9" }
              ]
            }
          ]
        }
        """.data(using: .utf8)!

        let cards = try VocabCardLoader.loadVocabCards(from: json)

        #expect(cards.count == 1)
        #expect(cards[0].meanings.count == 1)
        #expect(cards[0].meanings[0].english == "valid meaning")
    }

    @Test("Filters out cards with no valid meanings")
    func filterCardsWithNoValidMeanings() throws {
        let json = """
        {
          "version": "1.0",
          "metadata": {
            "generated": "2026-01-14T00:00:00.000Z",
            "cardCount": 2,
            "uniqueWords": 2
          },
          "cards": [
            {
              "id": "vocab-valid-m-A1",
              "baseWord": "valid",
              "gender": "masculine",
              "cefrLevel": "A1",
              "meanings": [{ "english": "valid", "cefrLevel": "A1" }]
            },
            {
              "id": "vocab-nomeanings-m-A1",
              "baseWord": "nomeanings",
              "gender": "masculine",
              "cefrLevel": "A1",
              "meanings": [{ "english": "invalid", "cefrLevel": "X9" }]
            }
          ]
        }
        """.data(using: .utf8)!

        let cards = try VocabCardLoader.loadVocabCards(from: json)

        #expect(cards.count == 1)
        #expect(cards[0].id == "vocab-valid-m-A1")
    }

    @Test("Cards have correct cardType")
    func cardTypeIsVocabulary() throws {
        let json = """
        {
          "version": "1.0",
          "metadata": {
            "generated": "2026-01-14T00:00:00.000Z",
            "cardCount": 1,
            "uniqueWords": 1
          },
          "cards": [
            {
              "id": "vocab-test-m-A1",
              "baseWord": "test",
              "gender": "masculine",
              "cefrLevel": "A1",
              "meanings": [{ "english": "test", "cefrLevel": "A1" }]
            }
          ]
        }
        """.data(using: .utf8)!

        let cards = try VocabCardLoader.loadVocabCards(from: json)

        #expect(cards[0].cardType == .vocabulary)
    }

    // MARK: - Context and Examples Tests

    @Test("Backward compatible - meanings without context and examples")
    func backwardCompatibleWithoutContextAndExamples() throws {
        let json = """
        {
          "version": "1.0",
          "metadata": {
            "generated": "2026-01-14T00:00:00.000Z",
            "cardCount": 1,
            "uniqueWords": 1
          },
          "cards": [
            {
              "id": "vocab-casa-f-A1",
              "baseWord": "casa",
              "gender": "feminine",
              "cefrLevel": "A1",
              "meanings": [
                { "english": "house", "cefrLevel": "A1" },
                { "english": "home", "cefrLevel": "A1" }
              ]
            }
          ]
        }
        """.data(using: .utf8)!

        let cards = try VocabCardLoader.loadVocabCards(from: json)

        #expect(cards.count == 1)
        #expect(cards[0].meanings.count == 2)

        // Check that context defaults to nil and examples to empty array
        #expect(cards[0].meanings[0].context == nil)
        #expect(cards[0].meanings[0].examples.isEmpty)
        #expect(cards[0].meanings[1].context == nil)
        #expect(cards[0].meanings[1].examples.isEmpty)
    }

    @Test("Loads meanings with context")
    func loadsMeaningsWithContext() throws {
        let json = """
        {
          "version": "1.0",
          "metadata": {
            "generated": "2026-01-14T00:00:00.000Z",
            "cardCount": 1,
            "uniqueWords": 1
          },
          "cards": [
            {
              "id": "vocab-quadra-f-A2",
              "baseWord": "quadra",
              "gender": "feminine",
              "cefrLevel": "A2",
              "meanings": [
                { "english": "court", "cefrLevel": "A2", "context": "basketball" },
                { "english": "block", "cefrLevel": "B1", "context": "geography" }
              ]
            }
          ]
        }
        """.data(using: .utf8)!

        let cards = try VocabCardLoader.loadVocabCards(from: json)

        #expect(cards.count == 1)
        #expect(cards[0].meanings.count == 2)

        #expect(cards[0].meanings[0].english == "court")
        #expect(cards[0].meanings[0].context == "basketball")

        #expect(cards[0].meanings[1].english == "block")
        #expect(cards[0].meanings[1].context == "geography")
    }

    @Test("Loads meanings with examples")
    func loadsMeaningsWithExamples() throws {
        let json = """
        {
          "version": "1.0",
          "metadata": {
            "generated": "2026-01-14T00:00:00.000Z",
            "cardCount": 1,
            "uniqueWords": 1
          },
          "cards": [
            {
              "id": "vocab-casa-f-A1",
              "baseWord": "casa",
              "gender": "feminine",
              "cefrLevel": "A1",
              "meanings": [
                {
                  "english": "house",
                  "cefrLevel": "A1",
                  "examples": ["A casa e grande.", "Eu moro nesta casa."]
                }
              ]
            }
          ]
        }
        """.data(using: .utf8)!

        let cards = try VocabCardLoader.loadVocabCards(from: json)

        #expect(cards.count == 1)
        #expect(cards[0].meanings.count == 1)

        #expect(cards[0].meanings[0].examples.count == 2)
        #expect(cards[0].meanings[0].examples[0] == "A casa e grande.")
        #expect(cards[0].meanings[0].examples[1] == "Eu moro nesta casa.")
    }

    @Test("Loads meanings with both context and examples")
    func loadsMeaningsWithContextAndExamples() throws {
        let json = """
        {
          "version": "1.0",
          "metadata": {
            "generated": "2026-01-14T00:00:00.000Z",
            "cardCount": 1,
            "uniqueWords": 1
          },
          "cards": [
            {
              "id": "vocab-quadra-f-A2",
              "baseWord": "quadra",
              "gender": "feminine",
              "cefrLevel": "A2",
              "meanings": [
                {
                  "english": "court",
                  "cefrLevel": "A2",
                  "context": "basketball",
                  "examples": ["Vamos jogar na quadra.", "A quadra esta cheia."]
                }
              ]
            }
          ]
        }
        """.data(using: .utf8)!

        let cards = try VocabCardLoader.loadVocabCards(from: json)

        #expect(cards.count == 1)

        let meaning = cards[0].meanings[0]
        #expect(meaning.english == "court")
        #expect(meaning.cefrLevel == .a2)
        #expect(meaning.context == "basketball")
        #expect(meaning.examples.count == 2)
        #expect(meaning.examples[0] == "Vamos jogar na quadra.")
        #expect(meaning.examples[1] == "A quadra esta cheia.")
    }

    @Test("Handles mixed meanings with and without context/examples")
    func handlesMixedMeanings() throws {
        let json = """
        {
          "version": "1.0",
          "metadata": {
            "generated": "2026-01-14T00:00:00.000Z",
            "cardCount": 1,
            "uniqueWords": 1
          },
          "cards": [
            {
              "id": "vocab-banco-m-A1",
              "baseWord": "banco",
              "gender": "masculine",
              "cefrLevel": "A1",
              "meanings": [
                { "english": "bank", "cefrLevel": "A1", "context": "finance" },
                { "english": "bench", "cefrLevel": "A1", "examples": ["Sentei no banco."] },
                { "english": "seat", "cefrLevel": "A2" }
              ]
            }
          ]
        }
        """.data(using: .utf8)!

        let cards = try VocabCardLoader.loadVocabCards(from: json)

        #expect(cards.count == 1)
        #expect(cards[0].meanings.count == 3)

        // First meaning: has context, no examples
        #expect(cards[0].meanings[0].english == "bank")
        #expect(cards[0].meanings[0].context == "finance")
        #expect(cards[0].meanings[0].examples.isEmpty)

        // Second meaning: no context, has examples
        #expect(cards[0].meanings[1].english == "bench")
        #expect(cards[0].meanings[1].context == nil)
        #expect(cards[0].meanings[1].examples == ["Sentei no banco."])

        // Third meaning: neither context nor examples
        #expect(cards[0].meanings[2].english == "seat")
        #expect(cards[0].meanings[2].context == nil)
        #expect(cards[0].meanings[2].examples.isEmpty)
    }

    @Test("Empty examples array is handled correctly")
    func emptyExamplesArray() throws {
        let json = """
        {
          "version": "1.0",
          "metadata": {
            "generated": "2026-01-14T00:00:00.000Z",
            "cardCount": 1,
            "uniqueWords": 1
          },
          "cards": [
            {
              "id": "vocab-casa-f-A1",
              "baseWord": "casa",
              "gender": "feminine",
              "cefrLevel": "A1",
              "meanings": [
                { "english": "house", "cefrLevel": "A1", "examples": [] }
              ]
            }
          ]
        }
        """.data(using: .utf8)!

        let cards = try VocabCardLoader.loadVocabCards(from: json)

        #expect(cards.count == 1)
        #expect(cards[0].meanings[0].examples.isEmpty)
    }
}

// MARK: - VocabMeaning displayEnglish Tests

@Suite("VocabMeaning displayEnglish Tests")
struct VocabMeaningDisplayEnglishTests {

    @Test("displayEnglish strips parenthetical context")
    func stripsParentheticalContext() {
        let meaning = VocabMeaning(
            english: "reins (for controlling a horse)",
            cefrLevel: .a2
        )

        #expect(meaning.displayEnglish == "reins")
    }

    @Test("displayEnglish preserves text without parentheses")
    func preservesTextWithoutParentheses() {
        let meaning = VocabMeaning(
            english: "house",
            cefrLevel: .a1
        )

        #expect(meaning.displayEnglish == "house")
    }

    @Test("displayEnglish strips various parenthetical patterns")
    func stripsVariousPatterns() {
        // Sports context
        let starter = VocabMeaning(english: "starter (sports player)", cefrLevel: .a2)
        #expect(starter.displayEnglish == "starter")

        // Metaphorical context
        let reinsMetaphor = VocabMeaning(english: "reins (metaphorical control/direction)", cefrLevel: .b1)
        #expect(reinsMetaphor.displayEnglish == "reins")

        // Technical context
        let degree = VocabMeaning(english: "degree (university qualification)", cefrLevel: .b1)
        #expect(degree.displayEnglish == "degree")

        // Action context
        let toStart = VocabMeaning(english: "to start (a conversation)", cefrLevel: .b1)
        #expect(toStart.displayEnglish == "to start")
    }

    @Test("displayEnglish handles nested parentheses by stopping at first")
    func handlesParenthesesAtFirstOccurrence() {
        // Edge case: nested or multiple parentheses
        let meaning = VocabMeaning(
            english: "test (context (nested))",
            cefrLevel: .a1
        )

        #expect(meaning.displayEnglish == "test")
    }

    @Test("displayEnglish trims whitespace correctly")
    func trimsWhitespaceCorrectly() {
        let meaning = VocabMeaning(
            english: "reins   (for controlling a horse)",
            cefrLevel: .a2
        )

        #expect(meaning.displayEnglish == "reins")
    }
}
