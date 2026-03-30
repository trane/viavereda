/*
import Testing
import Foundation
@testable import ViaVeredaCore

@Suite("Verb JSON Parsing Tests")
struct VerbJSONParsingTests {

    // Helper to load the verbs.json file
    private func loadVerbsJSON() throws -> Data {
        let fileURL = URL(fileURLWithPath: "/Users/andrewkuhnhausen/code/viavereda/Data/verbs.json")
        return try Data(contentsOf: fileURL)
    }

    @Test("Load and parse verbs.json successfully")
    func loadAndParseVerbs() throws {
        let data = try loadVerbsJSON()

        let decoder = JSONDecoder()
        let container = try decoder.decode(VerbsContainer.self, from: data)

        #expect(container.verbs.count > 0)
    }

    @Test("All 20 verbs are loaded from JSON")
    func all20VerbsLoaded() throws {
        let data = try loadVerbsJSON()

        let decoder = JSONDecoder()
        let container = try decoder.decode(VerbsContainer.self, from: data)

        #expect(container.verbs.count == 20)
    }

    @Test("Each verb has all 10 tenses")
    func eachVerbHasAll10Tenses() throws {
        let data = try loadVerbsJSON()

        let decoder = JSONDecoder()
        let container = try decoder.decode(VerbsContainer.self, from: data)

        for verb in container.verbs {
            #expect(verb.conjugations.count == 10, "Verb \(verb.id) should have 10 tenses")

            // Check that all 10 tenses are present
            #expect(verb.conjugations[.presente] != nil)
            #expect(verb.conjugations[.preteritoPerfeito] != nil)
            #expect(verb.conjugations[.preteritoImperfeito] != nil)
            #expect(verb.conjugations[.futuroDoPresente] != nil)
            #expect(verb.conjugations[.futuroDoPreterito] != nil)
            #expect(verb.conjugations[.presenteDoSubjuntivo] != nil)
            #expect(verb.conjugations[.preteritoImperfeitoDoSubjuntivo] != nil)
            #expect(verb.conjugations[.futuroDoSubjuntivo] != nil)
            #expect(verb.conjugations[.imperativo] != nil)
            #expect(verb.conjugations[.gerundioParticipio] != nil)
        }
    }

    @Test("Each tense has all 4 persons")
    func eachTenseHasAll4Persons() throws {
        let data = try loadVerbsJSON()

        let decoder = JSONDecoder()
        let container = try decoder.decode(VerbsContainer.self, from: data)

        for verb in container.verbs {
            for (tense, persons) in verb.conjugations {
                #expect(persons.count == 4, "Verb \(verb.id) tense \(tense.rawValue) should have 4 persons")

                // Check that all 4 persons are present
                #expect(persons[.eu] != nil)
                #expect(persons[.voce_ele_ela] != nil)
                #expect(persons[.nos] != nil)
                #expect(persons[.voces_eles_elas] != nil)
            }
        }
    }

    @Test("Each verb has sentence templates for all tenses")
    func eachVerbHasSentenceTemplates() throws {
        let data = try loadVerbsJSON()

        let decoder = JSONDecoder()
        let container = try decoder.decode(VerbsContainer.self, from: data)

        for verb in container.verbs {
            #expect(verb.sentenceTemplates.count == 10, "Verb \(verb.id) should have 10 sentence templates")

            // Check that all 10 tenses have sentence templates
            #expect(verb.sentenceTemplates[.presente] != nil)
            #expect(verb.sentenceTemplates[.preteritoPerfeito] != nil)
            #expect(verb.sentenceTemplates[.preteritoImperfeito] != nil)
            #expect(verb.sentenceTemplates[.futuroDoPresente] != nil)
            #expect(verb.sentenceTemplates[.futuroDoPreterito] != nil)
            #expect(verb.sentenceTemplates[.presenteDoSubjuntivo] != nil)
            #expect(verb.sentenceTemplates[.preteritoImperfeitoDoSubjuntivo] != nil)
            #expect(verb.sentenceTemplates[.futuroDoSubjuntivo] != nil)
            #expect(verb.sentenceTemplates[.imperativo] != nil)
            #expect(verb.sentenceTemplates[.gerundioParticipio] != nil)
        }
    }

    @Test("Validate irregular verb flags")
    func validateIrregularFlags() throws {
        let data = try loadVerbsJSON()

        let decoder = JSONDecoder()
        let container = try decoder.decode(VerbsContainer.self, from: data)

        // Common irregular verbs that should be marked as irregular
        let irregularVerbIds = ["ser", "estar", "ter", "fazer", "ir", "poder", "querer", "saber", "ver", "dar", "dizer", "conseguir"]

        for verbId in irregularVerbIds {
            if let verb = container.verbs.first(where: { $0.id == verbId }) {
                #expect(verb.isIrregular == true, "Verb \(verbId) should be marked as irregular")
            }
        }

        // Regular verbs that should not be marked as irregular
        let regularVerbIds = ["falar", "comer", "beber", "precisar", "gostar", "conhecer", "acreditar", "perceber"]

        for verbId in regularVerbIds {
            if let verb = container.verbs.first(where: { $0.id == verbId }) {
                #expect(verb.isIrregular == false, "Verb \(verbId) should be marked as regular")
            }
        }
    }

    @Test("Validate CEFR levels are assigned")
    func validateCEFRLevels() throws {
        let data = try loadVerbsJSON()

        let decoder = JSONDecoder()
        let container = try decoder.decode(VerbsContainer.self, from: data)

        // Check that each verb has a valid CEFR level
        for verb in container.verbs {
            let validLevels: [CEFRLevel] = [.a1, .a2, .b1, .b2, .c1, .c2]
            #expect(validLevels.contains(verb.cefrLevel), "Verb \(verb.id) should have a valid CEFR level")
        }

        // Check that basic verbs are A1
        let a1Verbs = ["ser", "estar", "ter", "fazer", "ir", "falar", "comer", "beber"]
        for verbId in a1Verbs {
            if let verb = container.verbs.first(where: { $0.id == verbId }) {
                #expect(verb.cefrLevel == .a1, "Verb \(verbId) should be A1 level")
            }
        }
    }

    @Test("Verify specific verb data - ser")
    func verifySerVerbData() throws {
        let data = try loadVerbsJSON()

        let decoder = JSONDecoder()
        let container = try decoder.decode(VerbsContainer.self, from: data)

        guard let serVerb = container.verbs.first(where: { $0.id == "ser" }) else {
            Issue.record("Verb 'ser' not found in JSON")
            return
        }

        #expect(serVerb.infinitive == "ser")
        #expect(serVerb.translation == "to be")
        #expect(serVerb.isIrregular == true)
        #expect(serVerb.isReflexive == false)
        #expect(serVerb.cefrLevel == .a1)

        // Check presente conjugations
        #expect(serVerb.conjugations[.presente]?[.eu] == "sou")
        #expect(serVerb.conjugations[.presente]?[.voce_ele_ela] == "é")
        #expect(serVerb.conjugations[.presente]?[.nos] == "somos")
        #expect(serVerb.conjugations[.presente]?[.voces_eles_elas] == "são")
    }

    @Test("Verify specific verb data - falar")
    func verifyFalarVerbData() throws {
        let data = try loadVerbsJSON()

        let decoder = JSONDecoder()
        let container = try decoder.decode(VerbsContainer.self, from: data)

        guard let falarVerb = container.verbs.first(where: { $0.id == "falar" }) else {
            Issue.record("Verb 'falar' not found in JSON")
            return
        }

        #expect(falarVerb.infinitive == "falar")
        #expect(falarVerb.translation == "to speak")
        #expect(falarVerb.isIrregular == false)
        #expect(falarVerb.isReflexive == false)
        #expect(falarVerb.cefrLevel == .a1)

        // Check presente conjugations
        #expect(falarVerb.conjugations[.presente]?[.eu] == "falo")
        #expect(falarVerb.conjugations[.presente]?[.voce_ele_ela] == "fala")
        #expect(falarVerb.conjugations[.presente]?[.nos] == "falamos")
        #expect(falarVerb.conjugations[.presente]?[.voces_eles_elas] == "falam")
    }

    @Test("Sentence templates contain placeholder")
    func sentenceTemplatesContainPlaceholder() throws {
        let data = try loadVerbsJSON()

        let decoder = JSONDecoder()
        let container = try decoder.decode(VerbsContainer.self, from: data)

        for verb in container.verbs {
            for (tense, template) in verb.sentenceTemplates {
                #expect(template.contains("____"), "Verb \(verb.id) tense \(tense.rawValue) sentence template should contain '____' placeholder")
            }
        }
    }

    @Test("All verb IDs are unique")
    func allVerbIDsAreUnique() throws {
        let data = try loadVerbsJSON()

        let decoder = JSONDecoder()
        let container = try decoder.decode(VerbsContainer.self, from: data)

        let ids = container.verbs.map { $0.id }
        let uniqueIds = Set(ids)

        #expect(ids.count == uniqueIds.count, "All verb IDs should be unique")
    }
}

// Helper struct to decode the verbs.json structure
private struct VerbsContainer: Codable {
    let verbs: [Verb]
}
*/