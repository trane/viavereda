import Testing
import Foundation
@testable import ViaVeredaCore

@Suite("Tense Tests")
struct TenseTests {

    @Test("All 13 tense cases are present")
    func allCasesPresent() {
        let allCases = Tense.allCases
        #expect(allCases.count == 13)
        #expect(allCases.contains(.presente))
        #expect(allCases.contains(.preteritoPerfeito))
        #expect(allCases.contains(.preteritoImperfeito))
        #expect(allCases.contains(.futuroDoPresente))
        #expect(allCases.contains(.futuroDoPreterito))
        #expect(allCases.contains(.presenteDoSubjuntivo))
        #expect(allCases.contains(.preteritoImperfeitoDoSubjuntivo))
        #expect(allCases.contains(.futuroDoSubjuntivo))
        #expect(allCases.contains(.imperativo))
        #expect(allCases.contains(.gerundioParticipio))
        #expect(allCases.contains(.futuroComposto))
        #expect(allCases.contains(.preteritoPerfeitoComposto))
        #expect(allCases.contains(.maisQuePerfeitoComposto))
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
        #expect(Tense.presente.rawValue == "presente")
        #expect(Tense.preteritoPerfeito.rawValue == "preterito-perfeito")
        #expect(Tense.preteritoImperfeito.rawValue == "preterito-imperfeito")
        #expect(Tense.futuroDoPresente.rawValue == "futuro-do-presente")
        #expect(Tense.futuroDoPreterito.rawValue == "futuro-do-preterito")
        #expect(Tense.presenteDoSubjuntivo.rawValue == "presente-do-subjuntivo")
        #expect(Tense.preteritoImperfeitoDoSubjuntivo.rawValue == "preterito-imperfeito-do-subjuntivo")
        #expect(Tense.futuroDoSubjuntivo.rawValue == "futuro-do-subjuntivo")
        #expect(Tense.imperativo.rawValue == "imperativo")
        #expect(Tense.gerundioParticipio.rawValue == "gerundio-participio")
        #expect(Tense.futuroComposto.rawValue == "futuro-composto")
        #expect(Tense.preteritoPerfeitoComposto.rawValue == "preterito-perfeito-composto")
        #expect(Tense.maisQuePerfeitoComposto.rawValue == "mais-que-perfeito-composto")
    }
}
