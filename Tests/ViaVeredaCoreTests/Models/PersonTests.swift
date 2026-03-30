import Testing
import Foundation
@testable import ViaVeredaCore

@Suite("Person Tests")
struct PersonTests {

    @Test("All cases are present")
    func allCasesPresent() {
        let allCases = Person.allCases
        #expect(allCases.count == 4)
        #expect(allCases.contains(.eu))
        #expect(allCases.contains(.voce_ele_ela))
        #expect(allCases.contains(.nos))
        #expect(allCases.contains(.voces_eles_elas))
    }

    @Test("subjectVariants returns correct values for eu")
    func subjectVariantsForEu() {
        let person = Person.eu
        let variants = person.subjectVariants
        #expect(variants == ["eu"])
    }

    @Test("subjectVariants returns correct values for voce_ele_ela")
    func subjectVariantsForVoceEleEla() {
        let person = Person.voce_ele_ela
        let variants = person.subjectVariants
        #expect(variants.count == 4)
        #expect(variants.contains("você"))
        #expect(variants.contains("ele"))
        #expect(variants.contains("ela"))
        #expect(variants.contains("a gente"))
    }

    @Test("subjectVariants returns correct values for nos")
    func subjectVariantsForNos() {
        let person = Person.nos
        let variants = person.subjectVariants
        #expect(variants == ["nós"])
    }

    @Test("subjectVariants returns correct values for voces_eles_elas")
    func subjectVariantsForVocesElesElas() {
        let person = Person.voces_eles_elas
        let variants = person.subjectVariants
        #expect(variants.count == 3)
        #expect(variants.contains("vocês"))
        #expect(variants.contains("eles"))
        #expect(variants.contains("elas"))
    }

    @Test("a gente is in voce_ele_ela variants")
    func aGenteInVoceEleElaVariants() {
        let person = Person.voce_ele_ela
        let variants = person.subjectVariants
        #expect(variants.contains("a gente"))
    }

    @Test("reflexivePronoun returns correct value for eu")
    func reflexivePronounForEu() {
        let person = Person.eu
        #expect(person.reflexivePronoun == "me")
    }

    @Test("reflexivePronoun returns correct value for voce_ele_ela")
    func reflexivePronounForVoceEleEla() {
        let person = Person.voce_ele_ela
        #expect(person.reflexivePronoun == "se")
    }

    @Test("reflexivePronoun returns correct value for nos")
    func reflexivePronounForNos() {
        let person = Person.nos
        #expect(person.reflexivePronoun == "nos")
    }

    @Test("reflexivePronoun returns correct value for voces_eles_elas")
    func reflexivePronounForVocesElesElas() {
        let person = Person.voces_eles_elas
        #expect(person.reflexivePronoun == "se")
    }

    @Test("Person is Codable")
    func isCodable() throws {
        let person = Person.voce_ele_ela

        let encoder = JSONEncoder()
        let data = try encoder.encode(person)

        let decoder = JSONDecoder()
        let decoded = try decoder.decode(Person.self, from: data)

        #expect(decoded == person)
    }
}
