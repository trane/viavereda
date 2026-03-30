import Testing
import Foundation
@testable import ViaVeredaCore

@Suite("Verb Tests")
struct VerbTests {

    @Test("Verb has all required properties")
    func hasAllProperties() {
        let conjugations: [Tense: [Person: String]] = [
            .presente: [
                .eu: "falo",
                .voce_ele_ela: "fala",
                .nos: "falamos",
                .voces_eles_elas: "falam"
            ]
        ]

        let sentenceTemplates: [Tense: String] = [
            .presente: "____ português."
        ]

        let verb = Verb(
            id: "falar",
            infinitive: "falar",
            translation: "to speak",
            isIrregular: false,
            isReflexive: false,
            cefrLevel: .a1,
            conjugations: conjugations,
            sentenceTemplates: sentenceTemplates
        )

        #expect(verb.id == "falar")
        #expect(verb.infinitive == "falar")
        #expect(verb.translation == "to speak")
        #expect(verb.isIrregular == false)
        #expect(verb.isReflexive == false)
        #expect(verb.cefrLevel == .a1)
        #expect(verb.conjugations.count == 1)
        #expect(verb.sentenceTemplates.count == 1)
    }

    @Test("Verb is Codable - encode and decode")
    func isCodable() throws {
        let conjugations: [Tense: [Person: String]] = [
            .presente: [
                .eu: "sou",
                .voce_ele_ela: "é",
                .nos: "somos",
                .voces_eles_elas: "são"
            ],
            .preteritoPerfeito: [
                .eu: "fui",
                .voce_ele_ela: "foi",
                .nos: "fomos",
                .voces_eles_elas: "foram"
            ]
        ]

        let sentenceTemplates: [Tense: String] = [
            .presente: "____ médico.",
            .preteritoPerfeito: "____ difícil ontem."
        ]

        let verb = Verb(
            id: "ser",
            infinitive: "ser",
            translation: "to be",
            isIrregular: true,
            isReflexive: false,
            cefrLevel: .a1,
            conjugations: conjugations,
            sentenceTemplates: sentenceTemplates
        )

        let encoder = JSONEncoder()
        let data = try encoder.encode(verb)

        let decoder = JSONDecoder()
        let decoded = try decoder.decode(Verb.self, from: data)

        #expect(decoded.id == verb.id)
        #expect(decoded.infinitive == verb.infinitive)
        #expect(decoded.translation == verb.translation)
        #expect(decoded.isIrregular == verb.isIrregular)
        #expect(decoded.isReflexive == verb.isReflexive)
        #expect(decoded.cefrLevel == verb.cefrLevel)
        #expect(decoded.conjugations.count == verb.conjugations.count)
        #expect(decoded.sentenceTemplates.count == verb.sentenceTemplates.count)
    }

    @Test("Verb conjugations can be accessed by tense and person")
    func conjugationsAccessible() {
        let conjugations: [Tense: [Person: String]] = [
            .presente: [
                .eu: "tenho",
                .voce_ele_ela: "tem",
                .nos: "temos",
                .voces_eles_elas: "têm"
            ]
        ]

        let sentenceTemplates: [Tense: String] = [
            .presente: "____ um carro."
        ]

        let verb = Verb(
            id: "ter",
            infinitive: "ter",
            translation: "to have",
            isIrregular: true,
            isReflexive: false,
            cefrLevel: .a1,
            conjugations: conjugations,
            sentenceTemplates: sentenceTemplates
        )

        #expect(verb.conjugations[.presente]?[.eu] == "tenho")
        #expect(verb.conjugations[.presente]?[.voce_ele_ela] == "tem")
        #expect(verb.conjugations[.presente]?[.nos] == "temos")
        #expect(verb.conjugations[.presente]?[.voces_eles_elas] == "têm")
    }

    @Test("Verb sentence templates can be accessed by tense")
    func sentenceTemplatesAccessible() {
        let conjugations: [Tense: [Person: String]] = [
            .presente: [
                .eu: "vou",
                .voce_ele_ela: "vai",
                .nos: "vamos",
                .voces_eles_elas: "vão"
            ]
        ]

        let sentenceTemplates: [Tense: String] = [
            .presente: "____ ao mercado."
        ]

        let verb = Verb(
            id: "ir",
            infinitive: "ir",
            translation: "to go",
            isIrregular: true,
            isReflexive: false,
            cefrLevel: .a1,
            conjugations: conjugations,
            sentenceTemplates: sentenceTemplates
        )

        #expect(verb.sentenceTemplates[.presente] == "____ ao mercado.")
    }

    @Test("Reflexive verb has isReflexive set to true")
    func reflexiveVerbFlag() {
        let conjugations: [Tense: [Person: String]] = [
            .presente: [
                .eu: "chamo",
                .voce_ele_ela: "chama",
                .nos: "chamamos",
                .voces_eles_elas: "chamam"
            ]
        ]

        let sentenceTemplates: [Tense: String] = [
            .presente: "____ João."
        ]

        let verb = Verb(
            id: "chamar-se",
            infinitive: "chamar-se",
            translation: "to be called",
            isIrregular: false,
            isReflexive: true,
            cefrLevel: .a1,
            conjugations: conjugations,
            sentenceTemplates: sentenceTemplates
        )

        #expect(verb.isReflexive == true)
    }
}
