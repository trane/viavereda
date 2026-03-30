import Testing
import Foundation
@testable import ViaVeredaCore

@Suite("CardPresenter Tests")
struct CardPresenterTests {

    // MARK: - Test Data Helpers

    func makeTestCard(isReflexive: Bool = false) -> ConjugationCard {
        let conjugations: [Person: String] = [
            .eu: "falo",
            .voce_ele_ela: "fala",
            .nos: "falamos",
            .voces_eles_elas: "falam"
        ]

        return ConjugationCard(
            id: "falar-presente",
            verbId: "falar",
            infinitive: "falar",
            tense: .presente,
            cefrLevel: .a1,
            isIrregular: false,
            isReflexive: isReflexive,
            sentenceTemplate: "____ português todos os dias.",
            conjugations: conjugations
        )
    }

    func makeReflexiveCard() -> ConjugationCard {
        let conjugations: [Person: String] = [
            .eu: "chamo",
            .voce_ele_ela: "chama",
            .nos: "chamamos",
            .voces_eles_elas: "chamam"
        ]

        return ConjugationCard(
            id: "chamar-se-presente",
            verbId: "chamar-se",
            infinitive: "chamar-se",
            tense: .presente,
            cefrLevel: .a1,
            isIrregular: false,
            isReflexive: true,
            sentenceTemplate: "____ João.",
            conjugations: conjugations
        )
    }

    func makeTestRecord() -> PracticeRecord {
        return PracticeRecord(cardId: "falar-presente", cardType: .conjugation)
    }

    // MARK: - selectPerson() Tests

    @Test("selectPerson returns valid subject variant")
    func selectPersonReturnsValidSubjectVariant() {
        let presenter = DefaultCardPresenter()
        let card = makeTestCard()
        let record = makeTestRecord()

        // Test that each call returns a valid subject variant
        for _ in 0..<10 {
            let result = presenter.selectPerson(for: card, record: record)

            let validVariants = result.person.subjectVariants
            #expect(validVariants.contains(result.subjectVariant))
        }
    }

    @Test("selectPerson is random")
    func selectPersonIsRandom() {
        let presenter = DefaultCardPresenter()
        let card = makeTestCard()
        let record = makeTestRecord()

        // Call selectPerson 100 times and collect results
        var personCounts: [Person: Int] = [:]
        for _ in 0..<100 {
            let (person, _) = presenter.selectPerson(for: card, record: record)
            personCounts[person, default: 0] += 1
        }

        // Verify all 4 persons were selected at least once (probabilistic)
        // With 100 trials and 4 persons, chance of missing one is ~0.000001
        #expect(personCounts.count == 4, "All 4 persons should be selected over 100 trials")

        // Verify no single person was selected more than 60 times (roughly random)
        for (person, count) in personCounts {
            #expect(count < 60, "\(person.rawValue) selected too frequently (\(count)/100)")
        }
    }

    // MARK: - validateAnswer() Tests

    @Test("validateAnswer is case-insensitive")
    func validateAnswerCaseInsensitive() {
        let presenter = DefaultCardPresenter()
        let card = makeTestCard()

        // Test various case combinations
        #expect(presenter.validateAnswer("falo", card: card, person: .eu) == true)
        #expect(presenter.validateAnswer("FALO", card: card, person: .eu) == true)
        #expect(presenter.validateAnswer("FaLo", card: card, person: .eu) == true)
        #expect(presenter.validateAnswer("Falo", card: card, person: .eu) == true)
    }

    @Test("validateAnswer trims whitespace")
    func validateAnswerTrimsWhitespace() {
        let presenter = DefaultCardPresenter()
        let card = makeTestCard()

        // Test whitespace trimming (standard spaces)
        #expect(presenter.validateAnswer("  falo  ", card: card, person: .eu) == true)
        #expect(presenter.validateAnswer(" falo", card: card, person: .eu) == true)
        #expect(presenter.validateAnswer("falo ", card: card, person: .eu) == true)
    }

    @Test("validateAnswer is accent-sensitive")
    func validateAnswerAccentSensitive() {
        let conjugations: [Person: String] = [
            .eu: "faço",
            .voce_ele_ela: "faz",
            .nos: "fazemos",
            .voces_eles_elas: "fazem"
        ]

        let card = ConjugationCard(
            id: "fazer-presente",
            verbId: "fazer",
            infinitive: "fazer",
            tense: .presente,
            cefrLevel: .a1,
            isIrregular: true,
            isReflexive: false,
            sentenceTemplate: "____ exercícios.",
            conjugations: conjugations
        )

        let presenter = DefaultCardPresenter()

        // Correct with accent
        #expect(presenter.validateAnswer("faço", card: card, person: .eu) == true)

        // Incorrect without accent
        #expect(presenter.validateAnswer("faco", card: card, person: .eu) == false)
    }

    @Test("validateAnswer handles reflexive verbs correctly")
    func validateAnswerReflexiveVerbs() {
        let presenter = DefaultCardPresenter()
        let card = makeReflexiveCard()

        // Test reflexive verb answers (with reflexive pronouns)
        #expect(presenter.validateAnswer("me chamo", card: card, person: .eu) == true)
        #expect(presenter.validateAnswer("se chama", card: card, person: .voce_ele_ela) == true)
        #expect(presenter.validateAnswer("nos chamamos", card: card, person: .nos) == true)
        #expect(presenter.validateAnswer("se chamam", card: card, person: .voces_eles_elas) == true)

        // Test without reflexive pronouns (should be incorrect)
        #expect(presenter.validateAnswer("chamo", card: card, person: .eu) == false)
        #expect(presenter.validateAnswer("chama", card: card, person: .voce_ele_ela) == false)
    }

    @Test("validateAnswer rejects incorrect answers")
    func validateAnswerRejectsIncorrect() {
        let presenter = DefaultCardPresenter()
        let card = makeTestCard()

        // Test incorrect answers
        #expect(presenter.validateAnswer("fala", card: card, person: .eu) == false)
        #expect(presenter.validateAnswer("falamos", card: card, person: .eu) == false)
        #expect(presenter.validateAnswer("wrong", card: card, person: .eu) == false)
        #expect(presenter.validateAnswer("", card: card, person: .eu) == false)
    }

    @Test("validateAnswer normalizes whitespace")
    func validateAnswerNormalizesWhitespace() {
        let conjugations: [Person: String] = [
            .eu: "tem parado",
            .voce_ele_ela: "tem parado",
            .nos: "temos parado",
            .voces_eles_elas: "têm parado"
        ]

        let card = ConjugationCard(
            id: "parar-preterito-perfeito-composto",
            verbId: "parar",
            infinitive: "parar",
            tense: .preteritoPerfeitoComposto,
            cefrLevel: .b1,
            isIrregular: false,
            isReflexive: false,
            sentenceTemplate: "____ muito.",
            conjugations: conjugations
        )

        let presenter = DefaultCardPresenter()

        // Correct answer is "tem parado"

        // Test non-breaking space (0xA0)
        let nbsp = "\u{00A0}"
        let answerWithNbsp = "tem\(nbsp)parado"
        #expect(presenter.validateAnswer(answerWithNbsp, card: card, person: .eu) == true)

        // Test multiple spaces
        let answerWithMultipleSpaces = "tem   parado"
        #expect(presenter.validateAnswer(answerWithMultipleSpaces, card: card, person: .eu) == true)

        // Test tabs
        let answerWithTab = "tem\tparado"
        #expect(presenter.validateAnswer(answerWithTab, card: card, person: .eu) == true)

        // Test mixed
        let answerMixed = " tem \u{00A0} parado  "
        #expect(presenter.validateAnswer(answerMixed, card: card, person: .eu) == true)
    }

    // MARK: - getCorrectAnswer() Tests

    @Test("getCorrectAnswer returns correct answer")
    func getCorrectAnswerReturnsCorrect() {
        let presenter = DefaultCardPresenter()
        let card = makeTestCard()

        #expect(presenter.getCorrectAnswer(card: card, person: .eu) == "falo")
        #expect(presenter.getCorrectAnswer(card: card, person: .voce_ele_ela) == "fala")
        #expect(presenter.getCorrectAnswer(card: card, person: .nos) == "falamos")
        #expect(presenter.getCorrectAnswer(card: card, person: .voces_eles_elas) == "falam")
    }

    @Test("getCorrectAnswer adds reflexive pronouns for reflexive verbs")
    func getCorrectAnswerReflexivePronouns() {
        let presenter = DefaultCardPresenter()
        let card = makeReflexiveCard()

        #expect(presenter.getCorrectAnswer(card: card, person: .eu) == "me chamo")
        #expect(presenter.getCorrectAnswer(card: card, person: .voce_ele_ela) == "se chama")
        #expect(presenter.getCorrectAnswer(card: card, person: .nos) == "nos chamamos")
        #expect(presenter.getCorrectAnswer(card: card, person: .voces_eles_elas) == "se chamam")
    }

    @Test("getCorrectAnswer does not add reflexive pronouns for non-reflexive verbs")
    func getCorrectAnswerNonReflexive() {
        let presenter = DefaultCardPresenter()
        let card = makeTestCard(isReflexive: false)

        // Verify answers don't contain reflexive pronouns
        let answerEu = presenter.getCorrectAnswer(card: card, person: .eu)
        let answerVoce = presenter.getCorrectAnswer(card: card, person: .voce_ele_ela)

        #expect(!answerEu.contains("me"))
        #expect(!answerVoce.contains("se"))
        #expect(answerEu == "falo")
        #expect(answerVoce == "fala")
    }
}
