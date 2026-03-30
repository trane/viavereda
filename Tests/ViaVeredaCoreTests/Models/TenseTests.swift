import Testing
import Foundation
@testable import ViaVeredaCore

@Suite("Tense Tests")
struct TenseTests {

    @Test("All 28 tense cases are present")
    func allCasesPresent() {
        let allCases = Tense.allCases
        #expect(allCases.count == 28)

        // Simple tenses
        #expect(allCases.contains(.presente))
        #expect(allCases.contains(.preteritoPerfeito))
        #expect(allCases.contains(.preteritoImperfeito))
        #expect(allCases.contains(.futuroDoPresente))
        #expect(allCases.contains(.futuroDoPreterito))
        #expect(allCases.contains(.presenteDoSubjuntivo))
        #expect(allCases.contains(.preteritoImperfeitoDoSubjuntivo))
        #expect(allCases.contains(.futuroDoSubjuntivo))
        #expect(allCases.contains(.gerundioParticipio))

        // Imperative (original and split)
        #expect(allCases.contains(.imperativo))
        #expect(allCases.contains(.imperativoAfirmativo))
        #expect(allCases.contains(.imperativoNegativo))

        // Continuous tenses
        #expect(allCases.contains(.presenteContinuo))
        #expect(allCases.contains(.passadoContinuo))
        #expect(allCases.contains(.futuroContinuo))
        #expect(allCases.contains(.presenteContinuoDoSubjuntivo))
        #expect(allCases.contains(.passadoContinuoDoSubjuntivo))
        #expect(allCases.contains(.futuroContinuoDoSubjuntivo))

        // Compound tenses
        #expect(allCases.contains(.futuroComposto))
        #expect(allCases.contains(.preteritoPerfeitoComposto))
        #expect(allCases.contains(.maisQuePerfeitoComposto))
        #expect(allCases.contains(.futuroDoPresenteComposto))
        #expect(allCases.contains(.futuroDoPreterítoComposto))

        // Compound subjunctive tenses
        #expect(allCases.contains(.preteritoPerfeitoDoSubjuntivo))
        #expect(allCases.contains(.preteritoMaisQuePerfeitoDoSubjuntivo))
        #expect(allCases.contains(.futuroCompostoDoSubjuntivo))

        // Infinitive tenses
        #expect(allCases.contains(.infinitivoPessoal))
        #expect(allCases.contains(.infinitivoPessoalComposto))
    }

    @Test("Tense is Codable - encode and decode presente")
    func isCodablePresente() throws {
        let tense = Tense.presente

        let encoder = JSONEncoder()
        let data = try encoder.encode(tense)

        let decoder = JSONDecoder()
        let decoded = try decoder.decode(Tense.self, from: data)

        #expect(decoded == tense)
    }

    @Test("Tense is Codable - encode and decode preteritoPerfeito")
    func isCodablePreteritoPerfeito() throws {
        let tense = Tense.preteritoPerfeito

        let encoder = JSONEncoder()
        let data = try encoder.encode(tense)

        let decoder = JSONDecoder()
        let decoded = try decoder.decode(Tense.self, from: data)

        #expect(decoded == tense)
    }

    @Test("Tense is Codable - encode and decode all cases")
    func isCodableAllCases() throws {
        for tense in Tense.allCases {
            let encoder = JSONEncoder()
            let data = try encoder.encode(tense)

            let decoder = JSONDecoder()
            let decoded = try decoder.decode(Tense.self, from: data)

            #expect(decoded == tense)
        }
    }

    @Test("Tense raw values are correct")
    func rawValuesAreCorrect() {
        // Simple tenses
        #expect(Tense.presente.rawValue == "presente")
        #expect(Tense.preteritoPerfeito.rawValue == "preterito-perfeito")
        #expect(Tense.preteritoImperfeito.rawValue == "preterito-imperfeito")
        #expect(Tense.futuroDoPresente.rawValue == "futuro-do-presente")
        #expect(Tense.futuroDoPreterito.rawValue == "futuro-do-preterito")
        #expect(Tense.presenteDoSubjuntivo.rawValue == "presente-do-subjuntivo")
        #expect(Tense.preteritoImperfeitoDoSubjuntivo.rawValue == "preterito-imperfeito-do-subjuntivo")
        #expect(Tense.futuroDoSubjuntivo.rawValue == "futuro-do-subjuntivo")
        #expect(Tense.gerundioParticipio.rawValue == "gerundio-participio")

        // Imperative (original and split)
        #expect(Tense.imperativo.rawValue == "imperativo")
        #expect(Tense.imperativoAfirmativo.rawValue == "imperativo-afirmativo")
        #expect(Tense.imperativoNegativo.rawValue == "imperativo-negativo")

        // Continuous tenses
        #expect(Tense.presenteContinuo.rawValue == "presente-continuo")
        #expect(Tense.passadoContinuo.rawValue == "passado-continuo")
        #expect(Tense.futuroContinuo.rawValue == "futuro-continuo")
        #expect(Tense.presenteContinuoDoSubjuntivo.rawValue == "presente-continuo-do-subjuntivo")
        #expect(Tense.passadoContinuoDoSubjuntivo.rawValue == "passado-continuo-do-subjuntivo")
        #expect(Tense.futuroContinuoDoSubjuntivo.rawValue == "futuro-continuo-do-subjuntivo")

        // Compound tenses
        #expect(Tense.futuroComposto.rawValue == "futuro-composto")
        #expect(Tense.preteritoPerfeitoComposto.rawValue == "preterito-perfeito-composto")
        #expect(Tense.maisQuePerfeitoComposto.rawValue == "mais-que-perfeito-composto")
        #expect(Tense.futuroDoPresenteComposto.rawValue == "futuro-do-presente-composto")
        #expect(Tense.futuroDoPreterítoComposto.rawValue == "futuro-do-preterito-composto")

        // Compound subjunctive tenses
        #expect(Tense.preteritoPerfeitoDoSubjuntivo.rawValue == "preterito-perfeito-do-subjuntivo")
        #expect(Tense.preteritoMaisQuePerfeitoDoSubjuntivo.rawValue == "preterito-mais-que-perfeito-do-subjuntivo")
        #expect(Tense.futuroCompostoDoSubjuntivo.rawValue == "futuro-composto-do-subjuntivo")

        // Infinitive tenses
        #expect(Tense.infinitivoPessoal.rawValue == "infinitivo-pessoal")
        #expect(Tense.infinitivoPessoalComposto.rawValue == "infinitivo-pessoal-composto")
    }

    // MARK: - New Tense Tests

    @Test("Tense enum includes all continuous tenses")
    func includesContinuousTenses() {
        let continuousTenses: [Tense] = [
            .presenteContinuo,
            .passadoContinuo,
            .futuroContinuo,
            .presenteContinuoDoSubjuntivo,
            .passadoContinuoDoSubjuntivo,
            .futuroContinuoDoSubjuntivo
        ]

        for tense in continuousTenses {
            #expect(Tense.allCases.contains(tense))
        }
    }

    @Test("Tense enum includes all compound subjunctive tenses")
    func includesCompoundSubjunctiveTenses() {
        let subjunctiveTenses: [Tense] = [
            .preteritoPerfeitoDoSubjuntivo,
            .preteritoMaisQuePerfeitoDoSubjuntivo,
            .futuroCompostoDoSubjuntivo
        ]

        for tense in subjunctiveTenses {
            #expect(Tense.allCases.contains(tense))
        }
    }

    @Test("Tense enum includes infinitivo pessoal tenses")
    func includesInfinitivoPessoal() {
        #expect(Tense.allCases.contains(.infinitivoPessoal))
        #expect(Tense.allCases.contains(.infinitivoPessoalComposto))
    }

    @Test("Tense enum includes split imperative tenses")
    func includesSplitImperativeTenses() {
        #expect(Tense.allCases.contains(.imperativoAfirmativo))
        #expect(Tense.allCases.contains(.imperativoNegativo))
    }

    @Test("Tense enum includes additional compound tenses")
    func includesAdditionalCompoundTenses() {
        #expect(Tense.allCases.contains(.futuroDoPresenteComposto))
        #expect(Tense.allCases.contains(.futuroDoPreterítoComposto))
    }
}
