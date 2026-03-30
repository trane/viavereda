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
    /// Scene-setting context for the sentence (e.g., "Lendo para as criancas antes de dormir")
    public let sceneSetting: String?
    /// Natural English translation of the sentence (e.g., "I speak Portuguese with my kids")
    public let translationNatural: String?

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
        conjugations: [Person: String],
        sceneSetting: String? = nil,
        translationNatural: String? = nil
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
        self.sceneSetting = sceneSetting
        self.translationNatural = translationNatural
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

    /// Localization key for the tense hint of this card. Use with `LocalizedStringKey` or `String(localized:)`.
    public var tenseHintKey: String {
        tense.hintKey
    }
}

// MARK: - Codable
extension ConjugationCard: Codable {
    enum CodingKeys: String, CodingKey {
        case id, verbId, infinitive, tense, cefrLevel, isIrregular, isReflexive, sentenceTemplate, conjugations, sceneSetting, translationNatural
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
        sceneSetting = try container.decodeIfPresent(String.self, forKey: .sceneSetting)
        translationNatural = try container.decodeIfPresent(String.self, forKey: .translationNatural)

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
        try container.encodeIfPresent(sceneSetting, forKey: .sceneSetting)
        try container.encodeIfPresent(translationNatural, forKey: .translationNatural)

        // Encode conjugations with string keys
        let conjugationsDict = Dictionary(uniqueKeysWithValues: conjugations.map { ($0.key.rawValue, $0.value) })
        try container.encode(conjugationsDict, forKey: .conjugations)
    }
}
