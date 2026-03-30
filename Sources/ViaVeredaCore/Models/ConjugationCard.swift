import Foundation

public struct ConjugationCard: Card, Sendable, Equatable, Identifiable {
    public let id: String              // "falar-presente"
    public let verbId: String
    public let infinitive: String
    public let tense: Tense
    public let cefrLevel: CEFRLevel
    public let isIrregular: Bool
    public let isReflexive: Bool
    public let sentenceTemplate: String
    public let conjugations: [Person: String]

    public var cardType: CardType { .conjugation }

    public init(
        id: String,
        verbId: String,
        infinitive: String,
        tense: Tense,
        cefrLevel: CEFRLevel,
        isIrregular: Bool,
        isReflexive: Bool,
        sentenceTemplate: String,
        conjugations: [Person: String]
    ) {
        self.id = id
        self.verbId = verbId
        self.infinitive = infinitive
        self.tense = tense
        self.cefrLevel = cefrLevel
        self.isIrregular = isIrregular
        self.isReflexive = isReflexive
        self.sentenceTemplate = sentenceTemplate
        self.conjugations = conjugations
    }

    public func questionText(for person: Person) -> String {
        let subjectVariant = person.subjectVariants.randomElement() ?? person.rawValue
        return sentenceTemplate.replacingOccurrences(of: "____", with: "(\(subjectVariant))")
    }

    public func correctAnswer(for person: Person) -> String {
        guard let conjugation = conjugations[person] else { return "" }
        if isReflexive {
            return "\(person.reflexivePronoun) \(conjugation)"
        }
        return conjugation
    }
}

// MARK: - Codable
extension ConjugationCard: Codable {
    enum CodingKeys: String, CodingKey {
        case id, verbId, infinitive, tense, cefrLevel, isIrregular, isReflexive, sentenceTemplate, conjugations
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        verbId = try container.decode(String.self, forKey: .verbId)
        infinitive = try container.decode(String.self, forKey: .infinitive)
        tense = try container.decode(Tense.self, forKey: .tense)
        cefrLevel = try container.decode(CEFRLevel.self, forKey: .cefrLevel)
        isIrregular = try container.decode(Bool.self, forKey: .isIrregular)
        isReflexive = try container.decode(Bool.self, forKey: .isReflexive)
        sentenceTemplate = try container.decode(String.self, forKey: .sentenceTemplate)

        // Decode conjugations dictionary with string keys, then convert to Person keys
        let conjugationsDict = try container.decode([String: String].self, forKey: .conjugations)
        var personConjugations: [Person: String] = [:]
        for (key, value) in conjugationsDict {
            if let person = Person(rawValue: key) {
                personConjugations[person] = value
            }
        }
        conjugations = personConjugations
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(verbId, forKey: .verbId)
        try container.encode(infinitive, forKey: .infinitive)
        try container.encode(tense, forKey: .tense)
        try container.encode(cefrLevel, forKey: .cefrLevel)
        try container.encode(isIrregular, forKey: .isIrregular)
        try container.encode(isReflexive, forKey: .isReflexive)
        try container.encode(sentenceTemplate, forKey: .sentenceTemplate)

        // Encode conjugations with string keys
        let conjugationsDict = Dictionary(uniqueKeysWithValues: conjugations.map { ($0.key.rawValue, $0.value) })
        try container.encode(conjugationsDict, forKey: .conjugations)
    }
}
