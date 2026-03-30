import Foundation

struct Verb: Codable, Identifiable, Sendable {
    let id: String
    let infinitive: String
    let translation: String
    let isIrregular: Bool
    let isReflexive: Bool
    let cefrLevel: CEFRLevel
    let conjugations: [Tense: [Person: String]]
    let sentenceTemplates: [Tense: String]

    enum CodingKeys: String, CodingKey {
        case id, infinitive, translation, isIrregular, isReflexive, cefrLevel, conjugations, sentenceTemplates
    }

    init(id: String, infinitive: String, translation: String, isIrregular: Bool, isReflexive: Bool, cefrLevel: CEFRLevel, conjugations: [Tense: [Person: String]], sentenceTemplates: [Tense: String]) {
        self.id = id
        self.infinitive = infinitive
        self.translation = translation
        self.isIrregular = isIrregular
        self.isReflexive = isReflexive
        self.cefrLevel = cefrLevel
        self.conjugations = conjugations
        self.sentenceTemplates = sentenceTemplates
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        infinitive = try container.decode(String.self, forKey: .infinitive)
        translation = try container.decode(String.self, forKey: .translation)
        isIrregular = try container.decode(Bool.self, forKey: .isIrregular)
        isReflexive = try container.decode(Bool.self, forKey: .isReflexive)
        cefrLevel = try container.decode(CEFRLevel.self, forKey: .cefrLevel)

        // Decode conjugations: [Tense: [Person: String]]
        let conjugationsDict = try container.decode([String: [String: String]].self, forKey: .conjugations)
        var decodedConjugations: [Tense: [Person: String]] = [:]
        for (tenseKey, personDict) in conjugationsDict {
            guard let tense = Tense(rawValue: tenseKey) else { continue }
            var persons: [Person: String] = [:]
            for (personKey, conjugation) in personDict {
                guard let person = Person(rawValue: personKey) else { continue }
                persons[person] = conjugation
            }
            decodedConjugations[tense] = persons
        }
        conjugations = decodedConjugations

        // Decode sentenceTemplates: [Tense: String]
        let templatesDict = try container.decode([String: String].self, forKey: .sentenceTemplates)
        var decodedTemplates: [Tense: String] = [:]
        for (tenseKey, template) in templatesDict {
            guard let tense = Tense(rawValue: tenseKey) else { continue }
            decodedTemplates[tense] = template
        }
        sentenceTemplates = decodedTemplates
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(infinitive, forKey: .infinitive)
        try container.encode(translation, forKey: .translation)
        try container.encode(isIrregular, forKey: .isIrregular)
        try container.encode(isReflexive, forKey: .isReflexive)
        try container.encode(cefrLevel, forKey: .cefrLevel)

        // Encode conjugations
        var conjugationsDict: [String: [String: String]] = [:]
        for (tense, persons) in conjugations {
            var personDict: [String: String] = [:]
            for (person, conjugation) in persons {
                personDict[person.rawValue] = conjugation
            }
            conjugationsDict[tense.rawValue] = personDict
        }
        try container.encode(conjugationsDict, forKey: .conjugations)

        // Encode sentenceTemplates
        var templatesDict: [String: String] = [:]
        for (tense, template) in sentenceTemplates {
            templatesDict[tense.rawValue] = template
        }
        try container.encode(templatesDict, forKey: .sentenceTemplates)
    }
}
