import Foundation

public enum CardLoaderError: Error {
    case invalidJSON
    case fileNotFound(String)
}

// MARK: - App Data V2 Models
private struct AppDataV2: Codable {
    let version: String
    let metadata: Metadata
    let presets: [PresetDTO]?
    let lemmas: [Lemma]
    let forms: [Form]
    let sentences: [Sentence]

    struct Metadata: Codable {
        let generated: String
        let verbCount: Int
        let formCount: Int
        let sentenceCount: Int
        let presetCount: Int?
    }

    struct PresetDTO: Codable {
        let id: String
        let name: String
        let tenses: [String]
        let verbs: [String]?
        let persons: [String]?
    }

    struct Lemma: Codable {
        let id: String
        let frequencyRank: Int
        let transitivity: String
    }

    struct Form: Codable {
        let id: String
        let lemma: String
        let tense: String
        let person: String
        let form: String
        let cefrLevel: String
    }

    struct Sentence: Codable {
        let id: String
        let template: String
        let blanks: [Blank]
        let vocabLevel: String

        struct Blank: Codable {
            let position: Int
            let type: String
            let valid: [Valid]

            struct Valid: Codable {
                let lemma: String
                let tense: String
            }
        }
    }
}

public enum CardLoader {

    public static func loadConjugationCards(from data: Data) throws -> [ConjugationCard] {
        do {
            let decoder = JSONDecoder()
            return try decoder.decode([ConjugationCard].self, from: data)
        } catch {
            throw CardLoaderError.invalidJSON
        }
    }

    public static func loadConjugationCards(fromBundle bundle: Bundle, fileName: String) throws -> [ConjugationCard] {
        guard let url = bundle.url(forResource: fileName, withExtension: "json") else {
            throw CardLoaderError.fileNotFound(fileName)
        }
        let data = try Data(contentsOf: url)
        return try loadConjugationCards(from: data)
    }

    public static func loadConjugationCardsFromAppData(from data: Data) throws -> [ConjugationCard] {
        let decoder = JSONDecoder()
        let appData = try decoder.decode(AppDataV2.self, from: data)

        print("📊 Decoded app-data.json: \(appData.lemmas.count) lemmas, \(appData.forms.count) forms, \(appData.sentences.count) sentences")

        // Group forms by lemma and tense
        var formsByLemmaTense: [String: [AppDataV2.Form]] = [:]
        for form in appData.forms {
            let key = "\(form.lemma)-\(form.tense)"
            formsByLemmaTense[key, default: []].append(form)
        }

        print("🔑 Grouped into \(formsByLemmaTense.count) lemma-tense combinations")

        // Create cards for each lemma-tense combination
        var cards: [ConjugationCard] = []
        var tenseParseFailures = 0
        var cefrParseFailures = 0
        var incompleteConjugations = 0

        for (key, forms) in formsByLemmaTense {
            guard let firstForm = forms.first else { continue }

            let lemma = firstForm.lemma
            let tenseString = firstForm.tense
            let cefrLevelString = firstForm.cefrLevel

            // Parse tense
            guard let tense = Tense(rawValue: tenseString) else {
                if tenseParseFailures < 3 {
                    print("⚠️ Failed to parse unknown tense: '\(tenseString)'")
                }
                tenseParseFailures += 1
                continue
            }

            // Parse CEFR level (convert to lowercase to match enum)
            guard let cefrLevel = CEFRLevel(rawValue: cefrLevelString.lowercased()) else {
                if cefrParseFailures < 3 {
                    print("⚠️ Failed to parse CEFR level: '\(cefrLevelString)'")
                }
                cefrParseFailures += 1
                continue
            }

            // Find a sentence template for this lemma-tense combination
            let sentence = appData.sentences.first { sentence in
                sentence.blanks.contains { blank in
                    blank.valid.contains { valid in
                        valid.lemma == lemma && valid.tense == tenseString
                    }
                }
            }

            let sentenceTemplate = sentence?.template ?? "____ ."

            // Convert forms to conjugations dictionary
            var conjugations: [Person: String] = [:]
            for form in forms {
                let person = mapPersonString(form.person)
                if let person = person {
                    conjugations[person] = form.form
                }
            }

            // Only create card if we have all 4 conjugations
            guard conjugations.count == 4 else {
                incompleteConjugations += 1
                continue
            }

            let card = ConjugationCard(
                id: key,
                verbId: lemma,
                infinitive: lemma,
                tense: tense,
                cefrLevel: cefrLevel,
                isIrregular: false,
                isReflexive: false,
                sentenceTemplate: sentenceTemplate,
                conjugations: conjugations
            )

            cards.append(card)
        }

        print("❌ Filtering results:")
        print("   - Tense parse failures: \(tenseParseFailures)")
        print("   - CEFR parse failures: \(cefrParseFailures)")
        print("   - Incomplete conjugations: \(incompleteConjugations)")
        print("✅ Successfully created \(cards.count) cards")

        return cards
    }

    private static func mapPersonString(_ personString: String) -> Person? {
        switch personString {
        case "1s": return .eu
        case "3s": return .voce_ele_ela
        case "1p": return .nos
        case "3p": return .voces_eles_elas
        default: return nil
        }
    }

    public static func loadPresetsFromAppData(from data: Data) throws -> [Preset] {
        let decoder = JSONDecoder()
        let appData = try decoder.decode(AppDataV2.self, from: data)

        guard let presetDTOs = appData.presets else {
            return []
        }

        return presetDTOs.compactMap { dto -> Preset? in
            let tenses = dto.tenses.compactMap { Tense(rawValue: $0) }
            guard !tenses.isEmpty else { return nil }

            let persons = dto.persons?.compactMap { mapPersonString($0) }

            return Preset(
                id: dto.id,
                name: dto.name,
                tenses: tenses,
                verbs: dto.verbs,
                persons: persons
            )
        }
    }
}
