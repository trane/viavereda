import Testing
import Foundation
@testable import ViaVeredaCore

@Suite("ConjugationCard Tests")
struct ConjugationCardTests {

    @Test("ConjugationCard has all required properties")
    func hasAllProperties() {
        let conjugations: [Person: String] = [
            .eu: "falo",
            .voce_ele_ela: "fala",
            .nos: "falamos",
            .voces_eles_elas: "falam"
        ]

        let card = ConjugationCard(
            id: "falar-presente",
            verbId: "falar",
            infinitive: "falar",
            tense: .presente,
            cefrLevel: .a1,
            isIrregular: false,
            isReflexive: false,
            sentenceTemplate: "____ português todos os dias.",
            conjugations: conjugations
        )

        #expect(card.id == "falar-presente")
        #expect(card.verbId == "falar")
        #expect(card.infinitive == "falar")
        #expect(card.tense == .presente)
        #expect(card.cefrLevel == .a1)
        #expect(card.isIrregular == false)
        #expect(card.isReflexive == false)
        #expect(card.sentenceTemplate == "____ português todos os dias.")
        #expect(card.conjugations.count == 4)
    }

    @Test("ConjugationCard conforms to Card protocol")
    func conformsToCard() {
        let conjugations: [Person: String] = [
            .eu: "sou",
            .voce_ele_ela: "é",
            .nos: "somos",
            .voces_eles_elas: "são"
        ]

        let card = ConjugationCard(
            id: "ser-presente",
            verbId: "ser",
            infinitive: "ser",
            tense: .presente,
            cefrLevel: .a1,
            isIrregular: true,
            isReflexive: false,
            sentenceTemplate: "____ médico.",
            conjugations: conjugations
        )

        #expect(card.cardType == .conjugation)
        #expect(card.cefrLevel == .a1)
    }

    @Test("questionText(for:) generates correct question with subject variant")
    func questionTextGeneration() {
        let conjugations: [Person: String] = [
            .eu: "tenho",
            .voce_ele_ela: "tem",
            .nos: "temos",
            .voces_eles_elas: "têm"
        ]

        let card = ConjugationCard(
            id: "ter-presente",
            verbId: "ter",
            infinitive: "ter",
            tense: .presente,
            cefrLevel: .a1,
            isIrregular: true,
            isReflexive: false,
            sentenceTemplate: "____ um carro novo.",
            conjugations: conjugations
        )

        // Test for .eu
        let questionForEu = card.questionText(for: .eu)
        #expect(questionForEu == "(eu) um carro novo.")

        // Test that question contains a valid subject variant for .voce_ele_ela
        let questionForVoceEleEla = card.questionText(for: .voce_ele_ela)
        let validSubjects = ["(você)", "(ele)", "(ela)", "(a gente)"]
        let containsValidSubject = validSubjects.contains { questionForVoceEleEla.contains($0) }
        #expect(containsValidSubject)
    }

    @Test("correctAnswer(for:) returns correct conjugation")
    func correctAnswerForPerson() {
        let conjugations: [Person: String] = [
            .eu: "faço",
            .voce_ele_ela: "faz",
            .nos: "fazemos",
            .voces_eles_elas: "fazem"
        ]

        let card = ConjugationCard(
            id: "fazer-presente",
            verbId: "fazer",
            infinitive: "fazer",
            tense: .presente,
            cefrLevel: .a1,
            isIrregular: true,
            isReflexive: false,
            sentenceTemplate: "____ exercícios todos os dias.",
            conjugations: conjugations
        )

        #expect(card.correctAnswer(for: .eu) == "faço")
        #expect(card.correctAnswer(for: .voce_ele_ela) == "faz")
        #expect(card.correctAnswer(for: .nos) == "fazemos")
        #expect(card.correctAnswer(for: .voces_eles_elas) == "fazem")
    }

    @Test("correctAnswer(for:) adds reflexive pronouns when isReflexive is true")
    func correctAnswerWithReflexivePronouns() {
        let conjugations: [Person: String] = [
            .eu: "chamo",
            .voce_ele_ela: "chama",
            .nos: "chamamos",
            .voces_eles_elas: "chamam"
        ]

        let card = ConjugationCard(
            id: "chamar-se-presente",
            verbId: "chamar-se",
            infinitive: "chamar-se",
            tense: .presente,
            cefrLevel: .a1,
            isIrregular: false,
            isReflexive: true,
            sentenceTemplate: "____ João.",
            conjugations: conjugations
        )

        #expect(card.correctAnswer(for: .eu) == "me chamo")
        #expect(card.correctAnswer(for: .voce_ele_ela) == "se chama")
        #expect(card.correctAnswer(for: .nos) == "nos chamamos")
        #expect(card.correctAnswer(for: .voces_eles_elas) == "se chamam")
    }

    @Test("correctAnswer(for:) does not add reflexive pronouns when isReflexive is false")
    func correctAnswerWithoutReflexivePronouns() {
        let conjugations: [Person: String] = [
            .eu: "vou",
            .voce_ele_ela: "vai",
            .nos: "vamos",
            .voces_eles_elas: "vão"
        ]

        let card = ConjugationCard(
            id: "ir-presente",
            verbId: "ir",
            infinitive: "ir",
            tense: .presente,
            cefrLevel: .a1,
            isIrregular: true,
            isReflexive: false,
            sentenceTemplate: "____ ao mercado agora.",
            conjugations: conjugations
        )

        #expect(card.correctAnswer(for: .eu) == "vou")
        #expect(card.correctAnswer(for: .voce_ele_ela) == "vai")
        #expect(card.correctAnswer(for: .nos) == "vamos")
        #expect(card.correctAnswer(for: .voces_eles_elas) == "vão")
    }

    @Test("ConjugationCard is Codable")
    func isCodable() throws {
        let conjugations: [Person: String] = [
            .eu: "estou",
            .voce_ele_ela: "está",
            .nos: "estamos",
            .voces_eles_elas: "estão"
        ]

        let card = ConjugationCard(
            id: "estar-presente",
            verbId: "estar",
            infinitive: "estar",
            tense: .presente,
            cefrLevel: .a1,
            isIrregular: true,
            isReflexive: false,
            sentenceTemplate: "____ em casa.",
            conjugations: conjugations
        )

        let encoder = JSONEncoder()
        let data = try encoder.encode(card)

        let decoder = JSONDecoder()
        let decoded = try decoder.decode(ConjugationCard.self, from: data)

        #expect(decoded.id == card.id)
        #expect(decoded.verbId == card.verbId)
        #expect(decoded.infinitive == card.infinitive)
        #expect(decoded.tense == card.tense)
        #expect(decoded.cefrLevel == card.cefrLevel)
        #expect(decoded.isIrregular == card.isIrregular)
        #expect(decoded.isReflexive == card.isReflexive)
        #expect(decoded.sentenceTemplate == card.sentenceTemplate)
    }

    @Test("ConjugationCard is Equatable")
    func isEquatable() {
        let conjugations: [Person: String] = [
            .eu: "dou",
            .voce_ele_ela: "dá",
            .nos: "damos",
            .voces_eles_elas: "dão"
        ]

        let card1 = ConjugationCard(
            id: "dar-presente",
            verbId: "dar",
            infinitive: "dar",
            tense: .presente,
            cefrLevel: .a2,
            isIrregular: true,
            isReflexive: false,
            sentenceTemplate: "____ presentes no Natal.",
            conjugations: conjugations
        )

        let card2 = ConjugationCard(
            id: "dar-presente",
            verbId: "dar",
            infinitive: "dar",
            tense: .presente,
            cefrLevel: .a2,
            isIrregular: true,
            isReflexive: false,
            sentenceTemplate: "____ presentes no Natal.",
            conjugations: conjugations
        )

        #expect(card1 == card2)
    }
}
