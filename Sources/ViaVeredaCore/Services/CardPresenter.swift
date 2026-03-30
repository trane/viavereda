import Foundation

public protocol CardPresenter: Sendable {
    func selectPerson(for card: ConjugationCard,
                     record: PracticeRecord) -> (person: Person, subjectVariant: String)
    func formatQuestion(card: ConjugationCard, person: Person,
                       subjectVariant: String) -> String
    func validateAnswer(_ userAnswer: String, card: ConjugationCard,
                       person: Person) -> Bool
    func getCorrectAnswer(card: ConjugationCard, person: Person) -> String
}

public struct DefaultCardPresenter: CardPresenter, Sendable {
    public init() {}

    public func selectPerson(for card: ConjugationCard,
                            record: PracticeRecord) -> (person: Person, subjectVariant: String) {
        // Random person selection as per PRD
        let allPersons = Person.allCases
        let person = allPersons.randomElement() ?? .eu

        // Random subject variant from Person.subjectVariants
        let subjectVariant = person.subjectVariants.randomElement() ?? person.rawValue

        return (person, subjectVariant)
    }

    public func formatQuestion(card: ConjugationCard, person: Person,
                              subjectVariant: String) -> String {
        return card.questionText(for: person)
    }

    public func validateAnswer(_ userAnswer: String, card: ConjugationCard,
                              person: Person) -> Bool {
        let correctAnswer = card.correctAnswer(for: person)

        // Normalize whitespace: replace all whitespace chars with space, then collapse multiple spaces
        // This handles non-breaking spaces, tabs, and multiple spaces
        let normalize: (String) -> String = { str in
            return str
                .components(separatedBy: .whitespacesAndNewlines)
                .filter { !$0.isEmpty }
                .joined(separator: " ")
                .lowercased()
        }

        return normalize(userAnswer) == normalize(correctAnswer)
    }

    public func getCorrectAnswer(card: ConjugationCard, person: Person) -> String {
        return card.correctAnswer(for: person)
    }
}
