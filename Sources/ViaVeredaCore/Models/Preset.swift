import Foundation

public struct Preset: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let name: String
    public let tenses: [Tense]
    public let verbs: [String]?
    public let persons: [Person]?

    public init(
        id: String,
        name: String,
        tenses: [Tense],
        verbs: [String]?,
        persons: [Person]?
    ) {
        self.id = id
        self.name = name
        self.tenses = tenses
        self.verbs = verbs
        self.persons = persons
    }
}
