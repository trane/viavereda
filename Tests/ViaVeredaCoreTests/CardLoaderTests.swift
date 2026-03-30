import Testing
import Foundation
@testable import ViaVeredaCore

@Suite("CardLoader Tests")
struct CardLoaderTests {

    @Test("Loads conjugation cards from JSON data")
    func loadFromData() throws {
        let json = """
        [
          {
            "id": "estar-presente",
            "verbId": "estar",
            "infinitive": "estar",
            "tense": "presente",
            "cefrLevel": "a1",
            "isIrregular": false,
            "isReflexive": false,
            "sentenceTemplate": "____ aqui.",
            "conjugations": {
              "eu": "estou",
              "voce_ele_ela": "está",
              "nos": "estamos",
              "voces_eles_elas": "estão"
            }
          }
        ]
        """.data(using: .utf8)!

        let cards = try CardLoader.loadConjugationCards(from: json)

        #expect(cards.count == 1)
        #expect(cards[0].id == "estar-presente")
        #expect(cards[0].infinitive == "estar")
        #expect(cards[0].conjugations[.eu] == "estou")
        #expect(cards[0].conjugations[.voce_ele_ela] == "está")
    }

    @Test("Throws error for invalid JSON")
    func invalidJSON() {
        let badJSON = "not valid json".data(using: .utf8)!

        #expect(throws: CardLoaderError.self) {
            try CardLoader.loadConjugationCards(from: badJSON)
        }
    }

    @Test("Loads conjugation cards from app-data v2.0 format")
    func loadFromAppDataV2() throws {
        let json = """
        {
          "version": "2.0",
          "metadata": {
            "generated": "2025-12-26T17:09:56.870Z",
            "verbCount": 1,
            "formCount": 4,
            "sentenceCount": 1
          },
          "lemmas": [
            {
              "id": "estar",
              "frequencyRank": 2,
              "transitivity": "linking"
            }
          ],
          "forms": [
            {
              "id": "estar-presente-1s",
              "lemma": "estar",
              "tense": "presente",
              "person": "1s",
              "form": "estou",
              "cefrLevel": "A1"
            },
            {
              "id": "estar-presente-3s",
              "lemma": "estar",
              "tense": "presente",
              "person": "3s",
              "form": "está",
              "cefrLevel": "A1"
            },
            {
              "id": "estar-presente-1p",
              "lemma": "estar",
              "tense": "presente",
              "person": "1p",
              "form": "estamos",
              "cefrLevel": "A1"
            },
            {
              "id": "estar-presente-3p",
              "lemma": "estar",
              "tense": "presente",
              "person": "3p",
              "form": "estão",
              "cefrLevel": "A1"
            }
          ],
          "sentences": [
            {
              "id": "estar-presente-aqui-001",
              "template": "____ aqui.",
              "blanks": [
                {
                  "position": 1,
                  "type": "form",
                  "valid": [
                    {
                      "lemma": "estar",
                      "tense": "presente"
                    }
                  ]
                }
              ],
              "vocabLevel": "A1"
            }
          ],
          "index": {}
        }
        """.data(using: .utf8)!

        let cards = try CardLoader.loadConjugationCardsFromAppData(from: json)

        #expect(cards.count == 1)

        let card = cards[0]
        #expect(card.id == "estar-presente")
        #expect(card.verbId == "estar")
        #expect(card.infinitive == "estar")
        #expect(card.tense == Tense.presente)
        #expect(card.cefrLevel == CEFRLevel.a1)
        #expect(card.sentenceTemplate == "____ aqui.")

        // Check all conjugations are present
        #expect(card.conjugations[Person.eu] == "estou")
        #expect(card.conjugations[Person.voce_ele_ela] == "está")
        #expect(card.conjugations[Person.nos] == "estamos")
        #expect(card.conjugations[Person.voces_eles_elas] == "estão")
    }

    @Test("Loads conjugation cards with hyphenated tenses")
    func loadHyphenatedTense() throws {
        let json = """
        {
          "version": "2.0",
          "metadata": {
            "generated": "2025-12-26T17:09:56.870Z",
            "verbCount": 1,
            "formCount": 4,
            "sentenceCount": 1
          },
          "lemmas": [{ "id": "falar", "frequencyRank": 1, "transitivity": "intransitive" }],
          "forms": [
            { "id": "f-1", "lemma": "falar", "tense": "preterito-perfeito", "person": "1s", "form": "falei", "cefrLevel": "A1" },
            { "id": "f-2", "lemma": "falar", "tense": "preterito-perfeito", "person": "3s", "form": "falou", "cefrLevel": "A1" },
            { "id": "f-3", "lemma": "falar", "tense": "preterito-perfeito", "person": "1p", "form": "falamos", "cefrLevel": "A1" },
            { "id": "f-4", "lemma": "falar", "tense": "preterito-perfeito", "person": "3p", "form": "falaram", "cefrLevel": "A1" }
          ],
          "sentences": [
            {
              "id": "s-1",
              "template": "____ ontem.",
              "blanks": [{ "position": 1, "type": "form", "valid": [{ "lemma": "falar", "tense": "preterito-perfeito" }] }],
              "vocabLevel": "A1"
            }
          ]
        }
        """.data(using: .utf8)!

        let cards = try CardLoader.loadConjugationCardsFromAppData(from: json)
        #expect(cards.count == 1)
        #expect(cards[0].tense == Tense.preteritoPerfeito)
    }

    @Test("loadPresetsFromAppData parses presets correctly")
    func loadsPresets() throws {
        let json = """
        {
            "version": "2.0",
            "metadata": {"generated": "2024-01-01", "verbCount": 1, "formCount": 1, "sentenceCount": 1, "presetCount": 1},
            "presets": [
                {"id": "a1-level-1", "name": "A1 - level 1", "tenses": ["presente"], "verbs": ["ser"], "persons": null}
            ],
            "lemmas": [],
            "forms": [],
            "sentences": []
        }
        """.data(using: .utf8)!

        let presets = try CardLoader.loadPresetsFromAppData(from: json)

        #expect(presets.count == 1)
        #expect(presets[0].id == "a1-level-1")
        #expect(presets[0].name == "A1 - level 1")
        #expect(presets[0].tenses == [.presente])
        #expect(presets[0].verbs == ["ser"])
        #expect(presets[0].persons == nil)
    }

    @Test("loadPresetsFromAppData parses presets with persons")
    func loadsPresetsWithPersons() throws {
        let json = """
        {
            "version": "2.0",
            "metadata": {"generated": "2024-01-01", "verbCount": 0, "formCount": 0, "sentenceCount": 0, "presetCount": 1},
            "presets": [
                {"id": "focused-practice", "name": "Focused Practice", "tenses": ["presente", "preterito-perfeito"], "verbs": null, "persons": ["1s", "3s"]}
            ],
            "lemmas": [],
            "forms": [],
            "sentences": []
        }
        """.data(using: .utf8)!

        let presets = try CardLoader.loadPresetsFromAppData(from: json)

        #expect(presets.count == 1)
        #expect(presets[0].id == "focused-practice")
        #expect(presets[0].tenses == [.presente, .preteritoPerfeito])
        #expect(presets[0].verbs == nil)
        #expect(presets[0].persons == [.eu, .voce_ele_ela])
    }

    @Test("loadPresetsFromAppData returns empty array when no presets field")
    func loadsPresetsEmptyWhenMissing() throws {
        let json = """
        {
            "version": "2.0",
            "metadata": {"generated": "2024-01-01", "verbCount": 0, "formCount": 0, "sentenceCount": 0},
            "lemmas": [],
            "forms": [],
            "sentences": []
        }
        """.data(using: .utf8)!

        let presets = try CardLoader.loadPresetsFromAppData(from: json)

        #expect(presets.isEmpty)
    }

    @Test("loadPresetsFromAppData filters out presets with invalid tenses")
    func filtersInvalidTenses() throws {
        let json = """
        {
            "version": "2.0",
            "metadata": {"generated": "2024-01-01", "verbCount": 0, "formCount": 0, "sentenceCount": 0, "presetCount": 2},
            "presets": [
                {"id": "valid", "name": "Valid", "tenses": ["presente"], "verbs": null, "persons": null},
                {"id": "invalid", "name": "Invalid", "tenses": ["unknown-tense"], "verbs": null, "persons": null}
            ],
            "lemmas": [],
            "forms": [],
            "sentences": []
        }
        """.data(using: .utf8)!

        let presets = try CardLoader.loadPresetsFromAppData(from: json)

        #expect(presets.count == 1)
        #expect(presets[0].id == "valid")
    }
}
