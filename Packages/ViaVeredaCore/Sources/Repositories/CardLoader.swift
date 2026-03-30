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
    let tenses: [TenseDTO]?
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

    struct TenseDTO: Codable {
        let id: String
        let name: String
        let baseCefrLevel: String
        let validPersons: [String]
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
        /// Scene-setting context for the sentence (e.g., "No restaurante")
        let sceneSetting: String?
        /// Natural English translation of the sentence
        let translationNatural: String?
        /// User-reported issue with this card
        let reportedIssue: CardIssueReport?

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

    /// Report of an issue with a card, submitted by a user
    struct CardIssueReport: Codable {
        /// When the issue was reported (ISO 8601 timestamp)
        let reportedAt: String
        /// User's comment describing the issue
        let comment: String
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
        let totalStart = CFAbsoluteTimeGetCurrent()

        // 1. Decode JSON
        let decodeStart = CFAbsoluteTimeGetCurrent()
        let decoder = JSONDecoder()
        let appData = try decoder.decode(AppDataV2.self, from: data)
        let decodeTime = (CFAbsoluteTimeGetCurrent() - decodeStart) * 1000
        print("⏱️ [CardLoader] JSON decode: \(String(format: "%.2f", decodeTime))ms (\(appData.forms.count) forms, \(appData.sentences.count) sentences)")

        // 2. Build tense lookup for expected person count
        var expectedPersonCount: [String: Int] = [:]
        if let tenses = appData.tenses {
            for tense in tenses {
                expectedPersonCount[tense.id] = tense.validPersons.count
            }
        }

        // 3. Group forms by lemma and tense
        let groupingStart = CFAbsoluteTimeGetCurrent()
        var formsByLemmaTense: [String: [AppDataV2.Form]] = [:]
        for form in appData.forms {
            let key = "\(form.lemma)-\(form.tense)"
            formsByLemmaTense[key, default: []].append(form)
        }
        let groupingTime = (CFAbsoluteTimeGetCurrent() - groupingStart) * 1000
        print("⏱️ [CardLoader] Form grouping: \(String(format: "%.2f", groupingTime))ms (\(formsByLemmaTense.count) groups)")

        // 4. Build sentence lookup dictionary (O(sentences) instead of O(groups × sentences))
        let sentenceLookupStart = CFAbsoluteTimeGetCurrent()
        var sentenceByLemmaTense: [String: AppDataV2.Sentence] = [:]
        for sentence in appData.sentences {
            for blank in sentence.blanks {
                for valid in blank.valid {
                    let key = "\(valid.lemma)-\(valid.tense)"
                    // First match wins (same behavior as .first)
                    if sentenceByLemmaTense[key] == nil {
                        sentenceByLemmaTense[key] = sentence
                    }
                }
            }
        }
        let sentenceLookupTime = (CFAbsoluteTimeGetCurrent() - sentenceLookupStart) * 1000
        print("⏱️ [CardLoader] Sentence lookup build: \(String(format: "%.2f", sentenceLookupTime))ms (\(sentenceByLemmaTense.count) entries)")

        // 5. Create cards for each lemma-tense combination
        let cardCreationStart = CFAbsoluteTimeGetCurrent()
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

            // Find sentence template using O(1) lookup
            let sentence = sentenceByLemmaTense[key]
            let sentenceTemplate = sentence?.template ?? "____ ."

            // Convert forms to conjugations dictionary
            var conjugations: [Person: String] = [:]
            for form in forms {
                let person = mapPersonString(form.person)
                if let person = person {
                    conjugations[person] = form.form
                }
            }

            // Check if we have all expected conjugations for this tense
            // (e.g., imperativo only has 3 persons, others have 4)
            let expected = expectedPersonCount[tenseString] ?? 4
            guard conjugations.count == expected else {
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
                conjugations: conjugations,
                sceneSetting: sentence?.sceneSetting,
                translationNatural: sentence?.translationNatural
            )

            cards.append(card)
        }
        let cardCreationTime = (CFAbsoluteTimeGetCurrent() - cardCreationStart) * 1000
        print("⏱️ [CardLoader] Card creation: \(String(format: "%.2f", cardCreationTime))ms (\(cards.count) cards)")

        // Only show filtering results if there were issues
        let totalIssues = tenseParseFailures + cefrParseFailures + incompleteConjugations
        if totalIssues > 0 {
            print("⚠️ [CardLoader] Filtering issues:")
            if tenseParseFailures > 0 {
                print("   - Tense parse failures: \(tenseParseFailures)")
            }
            if cefrParseFailures > 0 {
                print("   - CEFR parse failures: \(cefrParseFailures)")
            }
            if incompleteConjugations > 0 {
                print("   - Incomplete conjugations: \(incompleteConjugations)")
            }
        }

        let totalTime = (CFAbsoluteTimeGetCurrent() - totalStart) * 1000
        print("⏱️ [CardLoader] TOTAL loadConjugationCardsFromAppData: \(String(format: "%.2f", totalTime))ms")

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
