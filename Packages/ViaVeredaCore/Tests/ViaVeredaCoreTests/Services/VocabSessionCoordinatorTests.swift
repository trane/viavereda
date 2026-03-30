import Testing
import Foundation
@testable import ViaVeredaCore

@Suite("VocabSessionCoordinator Tests")
struct VocabSessionCoordinatorTests {

    // MARK: - Test Data Helpers

    func makeTestCard(id: String, baseWord: String, meanings: [String] = ["meaning1"]) -> VocabCard {
        VocabCard(
            id: id,
            baseWord: baseWord,
            gender: .masculine,
            cefrLevel: .a1,
            meanings: meanings.map { VocabMeaning(english: $0, cefrLevel: .a1) }
        )
    }

    func makeTestCards(count: Int) -> [VocabCard] {
        (0..<count).map { i in
            makeTestCard(id: "card\(i)", baseWord: "palavra\(i)", meanings: ["word\(i)"])
        }
    }

    func makeMultiMeaningCard() -> VocabCard {
        VocabCard(
            id: "multi",
            baseWord: "casa",
            gender: .feminine,
            cefrLevel: .a1,
            meanings: [
                VocabMeaning(english: "house", cefrLevel: .a1),
                VocabMeaning(english: "home", cefrLevel: .a1),
                VocabMeaning(english: "household", cefrLevel: .b1)
            ]
        )
    }

    // MARK: - Session Creation Tests

    @Test("createSession initializes with ptToEn phase")
    func createSessionInitializesWithPtToEnPhase() {
        let coordinator = DefaultVocabSessionCoordinator()
        let cards = makeTestCards(count: 3)

        let session = coordinator.createSession(cards: cards)

        #expect(session.phase == .ptToEn)
    }

    @Test("createSession sets currentIndex to 0")
    func createSessionSetsCurrentIndexToZero() {
        let coordinator = DefaultVocabSessionCoordinator()
        let cards = makeTestCards(count: 3)

        let session = coordinator.createSession(cards: cards)

        #expect(session.currentIndex == 0)
    }

    @Test("createSession starts with empty incorrectCardIndices")
    func createSessionStartsWithEmptyIncorrectCardIndices() {
        let coordinator = DefaultVocabSessionCoordinator()
        let cards = makeTestCards(count: 3)

        let session = coordinator.createSession(cards: cards)

        #expect(session.incorrectCardIndices.isEmpty)
    }

    @Test("createSession starts with empty partialAnswers")
    func createSessionStartsWithEmptyPartialAnswers() {
        let coordinator = DefaultVocabSessionCoordinator()
        let cards = makeTestCards(count: 3)

        let session = coordinator.createSession(cards: cards)

        #expect(session.partialAnswers.isEmpty)
    }

    @Test("createSession stores all cards")
    func createSessionStoresAllCards() {
        let coordinator = DefaultVocabSessionCoordinator()
        let cards = makeTestCards(count: 5)

        let session = coordinator.createSession(cards: cards)

        #expect(session.cards.count == 5)
        #expect(session.cards[0].id == "card0")
        #expect(session.cards[4].id == "card4")
    }

    // MARK: - PT→EN Phase Tests

    @Test("submitAnswer marks first attempt during ptToEn phase")
    func submitAnswerMarksFirstAttemptInPtToEn() {
        let coordinator = DefaultVocabSessionCoordinator()
        let cards = makeTestCards(count: 2)
        let session = coordinator.createSession(cards: cards)

        let (_, result) = coordinator.submitAnswer(state: session, answer: "word0", isCorrect: true)

        #expect(result.isFirstAttempt == true)
    }

    @Test("submitAnswer adds to incorrectCardIndices when wrong in ptToEn")
    func submitAnswerAddsToIncorrectWhenWrongInPtToEn() {
        let coordinator = DefaultVocabSessionCoordinator()
        let cards = makeTestCards(count: 3)
        let session = coordinator.createSession(cards: cards)

        let (newState, result) = coordinator.submitAnswer(state: session, answer: "wrong", isCorrect: false)

        #expect(result.isCorrect == false)
        #expect(newState.incorrectCardIndices.contains(0))
    }

    @Test("submitAnswer does not add to incorrectCardIndices when correct in ptToEn")
    func submitAnswerDoesNotAddToIncorrectWhenCorrectInPtToEn() {
        let coordinator = DefaultVocabSessionCoordinator()
        let cards = makeTestCards(count: 3)
        let session = coordinator.createSession(cards: cards)

        let (newState, result) = coordinator.submitAnswer(state: session, answer: "word0", isCorrect: true)

        #expect(result.isCorrect == true)
        #expect(newState.incorrectCardIndices.isEmpty)
    }

    @Test("submitAnswer returns English meanings as correct answers in ptToEn")
    func submitAnswerReturnsEnglishMeaningsInPtToEn() {
        let coordinator = DefaultVocabSessionCoordinator()
        let card = makeMultiMeaningCard()
        let session = coordinator.createSession(cards: [card])

        let (_, result) = coordinator.submitAnswer(state: session, answer: "house", isCorrect: true)

        #expect(result.correctAnswers.count == 3)
        #expect(result.correctAnswers.contains("house"))
        #expect(result.correctAnswers.contains("home"))
        #expect(result.correctAnswers.contains("household"))
    }

    @Test("advanceToNext increments currentIndex during ptToEn")
    func advanceToNextIncrementsIndexInPtToEn() {
        let coordinator = DefaultVocabSessionCoordinator()
        let cards = makeTestCards(count: 3)
        var session = coordinator.createSession(cards: cards)

        #expect(session.currentIndex == 0)

        session = coordinator.advanceToNext(state: session)
        #expect(session.currentIndex == 1)

        session = coordinator.advanceToNext(state: session)
        #expect(session.currentIndex == 2)
    }

    @Test("advanceToNext transitions to masteryPtToEn when incorrect cards exist")
    func advanceToNextTransitionsToMasteryPtToEnWhenIncorrect() {
        let coordinator = DefaultVocabSessionCoordinator()
        let cards = makeTestCards(count: 3)
        var session = coordinator.createSession(cards: cards)

        // Answer first card wrong
        let (state1, _) = coordinator.submitAnswer(state: session, answer: "wrong", isCorrect: false)
        session = coordinator.advanceToNext(state: state1)

        // Answer remaining cards correctly
        let (state2, _) = coordinator.submitAnswer(state: session, answer: "word1", isCorrect: true)
        session = coordinator.advanceToNext(state: state2)

        let (state3, _) = coordinator.submitAnswer(state: session, answer: "word2", isCorrect: true)
        session = coordinator.advanceToNext(state: state3)

        #expect(session.phase == .masteryPtToEn)
        #expect(session.currentIndex == 0)
        #expect(session.incorrectCardIndices == [0])
    }

    @Test("advanceToNext transitions to enToPt when all ptToEn correct")
    func advanceToNextTransitionsToEnToPtWhenAllCorrect() {
        let coordinator = DefaultVocabSessionCoordinator()
        let cards = makeTestCards(count: 2)
        var session = coordinator.createSession(cards: cards)

        // Answer all cards correctly
        let (state1, _) = coordinator.submitAnswer(state: session, answer: "word0", isCorrect: true)
        session = coordinator.advanceToNext(state: state1)

        let (state2, _) = coordinator.submitAnswer(state: session, answer: "word1", isCorrect: true)
        session = coordinator.advanceToNext(state: state2)

        #expect(session.phase == .enToPt)
        #expect(session.currentIndex == 0)
    }

    // MARK: - PT→EN Mastery Loop Tests

    @Test("effectiveCards returns only incorrect cards during masteryPtToEn")
    func effectiveCardsReturnsOnlyIncorrectInMasteryPtToEn() {
        let coordinator = DefaultVocabSessionCoordinator()
        let cards = makeTestCards(count: 4)
        var session = coordinator.createSession(cards: cards)

        // Mark cards 1 and 3 as incorrect
        let (state1, _) = coordinator.submitAnswer(state: session, answer: "word0", isCorrect: true)
        session = coordinator.advanceToNext(state: state1)

        let (state2, _) = coordinator.submitAnswer(state: session, answer: "wrong", isCorrect: false)
        session = coordinator.advanceToNext(state: state2)

        let (state3, _) = coordinator.submitAnswer(state: session, answer: "word2", isCorrect: true)
        session = coordinator.advanceToNext(state: state3)

        let (state4, _) = coordinator.submitAnswer(state: session, answer: "wrong", isCorrect: false)
        session = coordinator.advanceToNext(state: state4)

        #expect(session.phase == .masteryPtToEn)
        #expect(session.effectiveCards.count == 2)
        #expect(session.effectiveCards[0].id == "card1")
        #expect(session.effectiveCards[1].id == "card3")
    }

    @Test("submitAnswer removes from incorrectCardIndices when correct in masteryPtToEn")
    func submitAnswerRemovesFromIncorrectWhenCorrectInMasteryPtToEn() {
        let coordinator = DefaultVocabSessionCoordinator()
        let cards = makeTestCards(count: 2)
        var session = coordinator.createSession(cards: cards)

        // Get to mastery loop with card 0 incorrect
        let (state1, _) = coordinator.submitAnswer(state: session, answer: "wrong", isCorrect: false)
        session = coordinator.advanceToNext(state: state1)

        let (state2, _) = coordinator.submitAnswer(state: session, answer: "word1", isCorrect: true)
        session = coordinator.advanceToNext(state: state2)

        #expect(session.phase == .masteryPtToEn)
        #expect(session.incorrectCardIndices.contains(0))

        // Answer correctly in mastery loop
        let (newState, result) = coordinator.submitAnswer(state: session, answer: "word0", isCorrect: true)

        #expect(result.isCorrect == true)
        #expect(result.isFirstAttempt == false) // Mastery is not first attempt
        #expect(newState.incorrectCardIndices.isEmpty)
    }

    @Test("advanceToNext loops back in masteryPtToEn if incorrect cards remain")
    func advanceToNextLoopsBackInMasteryPtToEn() {
        let coordinator = DefaultVocabSessionCoordinator()
        let cards = makeTestCards(count: 2)
        var session = coordinator.createSession(cards: cards)

        // Get to mastery loop
        let (state1, _) = coordinator.submitAnswer(state: session, answer: "wrong", isCorrect: false)
        session = coordinator.advanceToNext(state: state1)

        let (state2, _) = coordinator.submitAnswer(state: session, answer: "word1", isCorrect: true)
        session = coordinator.advanceToNext(state: state2)

        #expect(session.phase == .masteryPtToEn)
        #expect(session.currentIndex == 0)

        // Answer wrong again
        let (state3, _) = coordinator.submitAnswer(state: session, answer: "wrong", isCorrect: false)
        session = coordinator.advanceToNext(state: state3)

        // Should loop back
        #expect(session.phase == .masteryPtToEn)
        #expect(session.currentIndex == 0)
    }

    @Test("advanceToNext transitions to enToPt when all mastered in masteryPtToEn")
    func advanceToNextTransitionsToEnToPtWhenMasteredInMasteryPtToEn() {
        let coordinator = DefaultVocabSessionCoordinator()
        let cards = makeTestCards(count: 2)
        var session = coordinator.createSession(cards: cards)

        // Get to mastery loop
        let (state1, _) = coordinator.submitAnswer(state: session, answer: "wrong", isCorrect: false)
        session = coordinator.advanceToNext(state: state1)

        let (state2, _) = coordinator.submitAnswer(state: session, answer: "word1", isCorrect: true)
        session = coordinator.advanceToNext(state: state2)

        #expect(session.phase == .masteryPtToEn)

        // Correct the incorrect card
        let (state3, _) = coordinator.submitAnswer(state: session, answer: "word0", isCorrect: true)
        session = coordinator.advanceToNext(state: state3)

        // Should transition to enToPt
        #expect(session.phase == .enToPt)
        #expect(session.currentIndex == 0)
        #expect(session.incorrectCardIndices.isEmpty)
    }

    // MARK: - EN→PT Phase Tests

    @Test("submitAnswer marks first attempt during enToPt phase")
    func submitAnswerMarksFirstAttemptInEnToPt() {
        let coordinator = DefaultVocabSessionCoordinator()
        let cards = makeTestCards(count: 1)
        var session = coordinator.createSession(cards: cards)

        // Complete ptToEn phase
        let (state1, _) = coordinator.submitAnswer(state: session, answer: "word0", isCorrect: true)
        session = coordinator.advanceToNext(state: state1)

        #expect(session.phase == .enToPt)

        let (_, result) = coordinator.submitAnswer(state: session, answer: "o palavra0", isCorrect: true)

        #expect(result.isFirstAttempt == true)
    }

    @Test("submitAnswer returns Portuguese word as correct answer in enToPt")
    func submitAnswerReturnsPortugueseWordInEnToPt() {
        let coordinator = DefaultVocabSessionCoordinator()
        let card = makeMultiMeaningCard()
        var session = coordinator.createSession(cards: [card])

        // Complete ptToEn phase
        let (state1, _) = coordinator.submitAnswer(state: session, answer: "house", isCorrect: true)
        session = coordinator.advanceToNext(state: state1)

        #expect(session.phase == .enToPt)

        let (_, result) = coordinator.submitAnswer(state: session, answer: "a casa", isCorrect: true)

        #expect(result.correctAnswers == ["a casa"])
    }

    @Test("advanceToNext transitions to masteryEnToPt when incorrect cards exist")
    func advanceToNextTransitionsToMasteryEnToPtWhenIncorrect() {
        let coordinator = DefaultVocabSessionCoordinator()
        let cards = makeTestCards(count: 2)
        var session = coordinator.createSession(cards: cards)

        // Complete ptToEn phase
        let (state1, _) = coordinator.submitAnswer(state: session, answer: "word0", isCorrect: true)
        session = coordinator.advanceToNext(state: state1)

        let (state2, _) = coordinator.submitAnswer(state: session, answer: "word1", isCorrect: true)
        session = coordinator.advanceToNext(state: state2)

        #expect(session.phase == .enToPt)

        // Answer first card wrong in enToPt
        let (state3, _) = coordinator.submitAnswer(state: session, answer: "wrong", isCorrect: false)
        session = coordinator.advanceToNext(state: state3)

        let (state4, _) = coordinator.submitAnswer(state: session, answer: "o palavra1", isCorrect: true)
        session = coordinator.advanceToNext(state: state4)

        #expect(session.phase == .masteryEnToPt)
        #expect(session.incorrectCardIndices == [0])
    }

    @Test("advanceToNext transitions to complete when all enToPt correct")
    func advanceToNextTransitionsToCompleteWhenAllEnToPtCorrect() {
        let coordinator = DefaultVocabSessionCoordinator()
        let cards = makeTestCards(count: 2)
        var session = coordinator.createSession(cards: cards)

        // Complete ptToEn phase
        let (state1, _) = coordinator.submitAnswer(state: session, answer: "word0", isCorrect: true)
        session = coordinator.advanceToNext(state: state1)

        let (state2, _) = coordinator.submitAnswer(state: session, answer: "word1", isCorrect: true)
        session = coordinator.advanceToNext(state: state2)

        #expect(session.phase == .enToPt)

        // Complete enToPt phase
        let (state3, _) = coordinator.submitAnswer(state: session, answer: "o palavra0", isCorrect: true)
        session = coordinator.advanceToNext(state: state3)

        let (state4, _) = coordinator.submitAnswer(state: session, answer: "o palavra1", isCorrect: true)
        session = coordinator.advanceToNext(state: state4)

        #expect(session.phase == .complete)
    }

    // MARK: - EN→PT Mastery Loop Tests

    @Test("submitAnswer removes from incorrectCardIndices when correct in masteryEnToPt")
    func submitAnswerRemovesFromIncorrectWhenCorrectInMasteryEnToPt() {
        let coordinator = DefaultVocabSessionCoordinator()
        let cards = makeTestCards(count: 2)
        var session = coordinator.createSession(cards: cards)

        // Complete ptToEn phase
        let (state1, _) = coordinator.submitAnswer(state: session, answer: "word0", isCorrect: true)
        session = coordinator.advanceToNext(state: state1)

        let (state2, _) = coordinator.submitAnswer(state: session, answer: "word1", isCorrect: true)
        session = coordinator.advanceToNext(state: state2)

        // enToPt phase with one incorrect
        let (state3, _) = coordinator.submitAnswer(state: session, answer: "wrong", isCorrect: false)
        session = coordinator.advanceToNext(state: state3)

        let (state4, _) = coordinator.submitAnswer(state: session, answer: "o palavra1", isCorrect: true)
        session = coordinator.advanceToNext(state: state4)

        #expect(session.phase == .masteryEnToPt)
        #expect(session.incorrectCardIndices.contains(0))

        // Correct in mastery loop
        let (newState, result) = coordinator.submitAnswer(state: session, answer: "o palavra0", isCorrect: true)

        #expect(result.isCorrect == true)
        #expect(result.isFirstAttempt == false)
        #expect(newState.incorrectCardIndices.isEmpty)
    }

    @Test("advanceToNext loops back in masteryEnToPt if incorrect cards remain")
    func advanceToNextLoopsBackInMasteryEnToPt() {
        let coordinator = DefaultVocabSessionCoordinator()
        let cards = makeTestCards(count: 2)
        var session = coordinator.createSession(cards: cards)

        // Complete ptToEn phase
        let (state1, _) = coordinator.submitAnswer(state: session, answer: "word0", isCorrect: true)
        session = coordinator.advanceToNext(state: state1)

        let (state2, _) = coordinator.submitAnswer(state: session, answer: "word1", isCorrect: true)
        session = coordinator.advanceToNext(state: state2)

        // enToPt phase with one incorrect
        let (state3, _) = coordinator.submitAnswer(state: session, answer: "wrong", isCorrect: false)
        session = coordinator.advanceToNext(state: state3)

        let (state4, _) = coordinator.submitAnswer(state: session, answer: "o palavra1", isCorrect: true)
        session = coordinator.advanceToNext(state: state4)

        #expect(session.phase == .masteryEnToPt)

        // Answer wrong again
        let (state5, _) = coordinator.submitAnswer(state: session, answer: "wrong", isCorrect: false)
        session = coordinator.advanceToNext(state: state5)

        // Should loop back
        #expect(session.phase == .masteryEnToPt)
        #expect(session.currentIndex == 0)
    }

    @Test("advanceToNext transitions to complete when all mastered in masteryEnToPt")
    func advanceToNextTransitionsToCompleteWhenMasteredInMasteryEnToPt() {
        let coordinator = DefaultVocabSessionCoordinator()
        let cards = makeTestCards(count: 2)
        var session = coordinator.createSession(cards: cards)

        // Complete ptToEn phase
        let (state1, _) = coordinator.submitAnswer(state: session, answer: "word0", isCorrect: true)
        session = coordinator.advanceToNext(state: state1)

        let (state2, _) = coordinator.submitAnswer(state: session, answer: "word1", isCorrect: true)
        session = coordinator.advanceToNext(state: state2)

        // enToPt phase with one incorrect
        let (state3, _) = coordinator.submitAnswer(state: session, answer: "wrong", isCorrect: false)
        session = coordinator.advanceToNext(state: state3)

        let (state4, _) = coordinator.submitAnswer(state: session, answer: "o palavra1", isCorrect: true)
        session = coordinator.advanceToNext(state: state4)

        #expect(session.phase == .masteryEnToPt)

        // Correct the incorrect card
        let (state5, _) = coordinator.submitAnswer(state: session, answer: "o palavra0", isCorrect: true)
        session = coordinator.advanceToNext(state: state5)

        #expect(session.phase == .complete)
    }

    // MARK: - Complete Phase Tests

    @Test("effectiveCards returns empty array in complete phase")
    func effectiveCardsReturnsEmptyInComplete() {
        let coordinator = DefaultVocabSessionCoordinator()
        let cards = makeTestCards(count: 1)
        var session = coordinator.createSession(cards: cards)

        // Complete both phases
        let (state1, _) = coordinator.submitAnswer(state: session, answer: "word0", isCorrect: true)
        session = coordinator.advanceToNext(state: state1)

        let (state2, _) = coordinator.submitAnswer(state: session, answer: "o palavra0", isCorrect: true)
        session = coordinator.advanceToNext(state: state2)

        #expect(session.phase == .complete)
        #expect(session.effectiveCards.isEmpty)
    }

    @Test("currentCard returns nil in complete phase")
    func currentCardReturnsNilInComplete() {
        let coordinator = DefaultVocabSessionCoordinator()
        let cards = makeTestCards(count: 1)
        var session = coordinator.createSession(cards: cards)

        // Complete both phases
        let (state1, _) = coordinator.submitAnswer(state: session, answer: "word0", isCorrect: true)
        session = coordinator.advanceToNext(state: state1)

        let (state2, _) = coordinator.submitAnswer(state: session, answer: "o palavra0", isCorrect: true)
        session = coordinator.advanceToNext(state: state2)

        #expect(session.phase == .complete)
        #expect(session.currentCard == nil)
    }

    // MARK: - Progressive Unlock Tests

    @Test("revealMeaning adds meaning index to partialAnswers")
    func revealMeaningAddsToPartialAnswers() {
        let coordinator = DefaultVocabSessionCoordinator()
        let card = makeMultiMeaningCard()
        let session = coordinator.createSession(cards: [card])

        let newState = coordinator.revealMeaning(state: session, meaningIndex: 0)

        #expect(newState.partialAnswers["multi"]?.contains(0) == true)
    }

    @Test("revealMeaning accumulates multiple meanings")
    func revealMeaningAccumulatesMeanings() {
        let coordinator = DefaultVocabSessionCoordinator()
        let card = makeMultiMeaningCard()
        var session = coordinator.createSession(cards: [card])

        session = coordinator.revealMeaning(state: session, meaningIndex: 0)
        session = coordinator.revealMeaning(state: session, meaningIndex: 2)

        let revealed = session.partialAnswers["multi"]
        #expect(revealed?.count == 2)
        #expect(revealed?.contains(0) == true)
        #expect(revealed?.contains(2) == true)
    }

    @Test("revealMeaning returns unchanged state if no current card")
    func revealMeaningReturnsUnchangedIfNoCurrentCard() {
        let coordinator = DefaultVocabSessionCoordinator()
        let cards = makeTestCards(count: 1)
        var session = coordinator.createSession(cards: cards)

        // Complete session
        let (state1, _) = coordinator.submitAnswer(state: session, answer: "word0", isCorrect: true)
        session = coordinator.advanceToNext(state: state1)

        let (state2, _) = coordinator.submitAnswer(state: session, answer: "o palavra0", isCorrect: true)
        session = coordinator.advanceToNext(state: state2)

        #expect(session.phase == .complete)
        #expect(session.currentCard == nil)

        let newState = coordinator.revealMeaning(state: session, meaningIndex: 0)

        #expect(newState.partialAnswers.isEmpty)
    }

    // MARK: - Full Session Flow Tests

    @Test("complete flow: all correct both phases -> complete")
    func completeFlowAllCorrectBothPhases() {
        let coordinator = DefaultVocabSessionCoordinator()
        let cards = makeTestCards(count: 3)
        var session = coordinator.createSession(cards: cards)

        #expect(session.phase == .ptToEn)

        // PT→EN phase: all correct
        for i in 0..<3 {
            let (state, result) = coordinator.submitAnswer(state: session, answer: "word\(i)", isCorrect: true)
            #expect(result.isCorrect == true)
            #expect(result.isFirstAttempt == true)
            session = coordinator.advanceToNext(state: state)
        }

        #expect(session.phase == .enToPt)
        #expect(session.incorrectCardIndices.isEmpty)

        // EN→PT phase: all correct
        for i in 0..<3 {
            let (state, result) = coordinator.submitAnswer(state: session, answer: "o palavra\(i)", isCorrect: true)
            #expect(result.isCorrect == true)
            #expect(result.isFirstAttempt == true)
            session = coordinator.advanceToNext(state: state)
        }

        #expect(session.phase == .complete)
    }

    @Test("complete flow: ptToEn errors -> mastery -> enToPt -> complete")
    func completeFlowPtToEnErrorsThenMastery() {
        let coordinator = DefaultVocabSessionCoordinator()
        let cards = makeTestCards(count: 2)
        var session = coordinator.createSession(cards: cards)

        // PT→EN: first card wrong
        let (state1, _) = coordinator.submitAnswer(state: session, answer: "wrong", isCorrect: false)
        session = coordinator.advanceToNext(state: state1)

        let (state2, _) = coordinator.submitAnswer(state: session, answer: "word1", isCorrect: true)
        session = coordinator.advanceToNext(state: state2)

        #expect(session.phase == .masteryPtToEn)
        #expect(session.incorrectCardIndices == [0])

        // PT→EN mastery: correct the card
        let (state3, result3) = coordinator.submitAnswer(state: session, answer: "word0", isCorrect: true)
        #expect(result3.isFirstAttempt == false)
        session = coordinator.advanceToNext(state: state3)

        #expect(session.phase == .enToPt)
        #expect(session.incorrectCardIndices.isEmpty)

        // EN→PT: all correct
        let (state4, _) = coordinator.submitAnswer(state: session, answer: "o palavra0", isCorrect: true)
        session = coordinator.advanceToNext(state: state4)

        let (state5, _) = coordinator.submitAnswer(state: session, answer: "o palavra1", isCorrect: true)
        session = coordinator.advanceToNext(state: state5)

        #expect(session.phase == .complete)
    }

    @Test("complete flow: both phases have errors -> both mastery loops")
    func completeFlowBothPhasesHaveErrors() {
        let coordinator = DefaultVocabSessionCoordinator()
        let cards = makeTestCards(count: 2)
        var session = coordinator.createSession(cards: cards)

        // PT→EN: first card wrong
        let (state1, _) = coordinator.submitAnswer(state: session, answer: "wrong", isCorrect: false)
        session = coordinator.advanceToNext(state: state1)

        let (state2, _) = coordinator.submitAnswer(state: session, answer: "word1", isCorrect: true)
        session = coordinator.advanceToNext(state: state2)

        #expect(session.phase == .masteryPtToEn)

        // PT→EN mastery
        let (state3, _) = coordinator.submitAnswer(state: session, answer: "word0", isCorrect: true)
        session = coordinator.advanceToNext(state: state3)

        #expect(session.phase == .enToPt)

        // EN→PT: second card wrong
        let (state4, _) = coordinator.submitAnswer(state: session, answer: "o palavra0", isCorrect: true)
        session = coordinator.advanceToNext(state: state4)

        let (state5, _) = coordinator.submitAnswer(state: session, answer: "wrong", isCorrect: false)
        session = coordinator.advanceToNext(state: state5)

        #expect(session.phase == .masteryEnToPt)
        #expect(session.incorrectCardIndices == [1])

        // EN→PT mastery
        let (state6, _) = coordinator.submitAnswer(state: session, answer: "o palavra1", isCorrect: true)
        session = coordinator.advanceToNext(state: state6)

        #expect(session.phase == .complete)
    }

    @Test("complete flow: multiple mastery iterations")
    func completeFlowMultipleMasteryIterations() {
        let coordinator = DefaultVocabSessionCoordinator()
        let cards = makeTestCards(count: 1)
        var session = coordinator.createSession(cards: cards)

        // PT→EN: wrong
        let (state1, _) = coordinator.submitAnswer(state: session, answer: "wrong", isCorrect: false)
        session = coordinator.advanceToNext(state: state1)

        #expect(session.phase == .masteryPtToEn)

        // Mastery iteration 1: wrong again
        let (state2, _) = coordinator.submitAnswer(state: session, answer: "wrong", isCorrect: false)
        session = coordinator.advanceToNext(state: state2)

        #expect(session.phase == .masteryPtToEn)
        #expect(session.currentIndex == 0)

        // Mastery iteration 2: wrong again
        let (state3, _) = coordinator.submitAnswer(state: session, answer: "wrong", isCorrect: false)
        session = coordinator.advanceToNext(state: state3)

        #expect(session.phase == .masteryPtToEn)
        #expect(session.currentIndex == 0)

        // Mastery iteration 3: finally correct
        let (state4, _) = coordinator.submitAnswer(state: session, answer: "word0", isCorrect: true)
        session = coordinator.advanceToNext(state: state4)

        #expect(session.phase == .enToPt)
    }

    @Test("currentCard returns correct card throughout session")
    func currentCardReturnsCorrectCardThroughoutSession() {
        let coordinator = DefaultVocabSessionCoordinator()
        let cards = makeTestCards(count: 3)
        var session = coordinator.createSession(cards: cards)

        // PT→EN phase
        #expect(session.currentCard?.id == "card0")

        session = coordinator.advanceToNext(state: session)
        #expect(session.currentCard?.id == "card1")

        session = coordinator.advanceToNext(state: session)
        #expect(session.currentCard?.id == "card2")

        // Mark card 1 as incorrect to enter mastery loop
        session.incorrectCardIndices.insert(1)
        session = coordinator.advanceToNext(state: session)

        #expect(session.phase == .masteryPtToEn)
        #expect(session.currentCard?.id == "card1")
    }

    // MARK: - Edge Cases

    @Test("handles empty cards array")
    func handlesEmptyCardsArray() {
        let coordinator = DefaultVocabSessionCoordinator()
        let session = coordinator.createSession(cards: [])

        #expect(session.cards.isEmpty)
        #expect(session.currentCard == nil)
        #expect(session.effectiveCards.isEmpty)
    }

    @Test("handles single card session")
    func handlesSingleCardSession() {
        let coordinator = DefaultVocabSessionCoordinator()
        let cards = makeTestCards(count: 1)
        var session = coordinator.createSession(cards: cards)

        // PT→EN: correct
        let (state1, _) = coordinator.submitAnswer(state: session, answer: "word0", isCorrect: true)
        session = coordinator.advanceToNext(state: state1)

        #expect(session.phase == .enToPt)

        // EN→PT: correct
        let (state2, _) = coordinator.submitAnswer(state: session, answer: "o palavra0", isCorrect: true)
        session = coordinator.advanceToNext(state: state2)

        #expect(session.phase == .complete)
    }

    @Test("incorrectCardIndices cleared when transitioning from masteryPtToEn to enToPt")
    func incorrectCardIndicesClearedOnPhaseTransition() {
        let coordinator = DefaultVocabSessionCoordinator()
        let cards = makeTestCards(count: 2)
        var session = coordinator.createSession(cards: cards)

        // PT→EN: one wrong
        let (state1, _) = coordinator.submitAnswer(state: session, answer: "wrong", isCorrect: false)
        session = coordinator.advanceToNext(state: state1)

        let (state2, _) = coordinator.submitAnswer(state: session, answer: "word1", isCorrect: true)
        session = coordinator.advanceToNext(state: state2)

        #expect(session.phase == .masteryPtToEn)
        #expect(session.incorrectCardIndices.contains(0))

        // Mastery: correct
        let (state3, _) = coordinator.submitAnswer(state: session, answer: "word0", isCorrect: true)
        session = coordinator.advanceToNext(state: state3)

        #expect(session.phase == .enToPt)
        #expect(session.incorrectCardIndices.isEmpty) // Should be cleared
    }

    @Test("state is immutable - original state unchanged after operations")
    func stateIsImmutable() {
        let coordinator = DefaultVocabSessionCoordinator()
        let cards = makeTestCards(count: 2)
        let originalSession = coordinator.createSession(cards: cards)

        // Perform operations
        let (newState, _) = coordinator.submitAnswer(state: originalSession, answer: "wrong", isCorrect: false)
        let advancedState = coordinator.advanceToNext(state: newState)
        let revealedState = coordinator.revealMeaning(state: originalSession, meaningIndex: 0)

        // Original should be unchanged
        #expect(originalSession.phase == .ptToEn)
        #expect(originalSession.currentIndex == 0)
        #expect(originalSession.incorrectCardIndices.isEmpty)
        #expect(originalSession.partialAnswers.isEmpty)

        // New states should have changes
        #expect(newState.incorrectCardIndices.contains(0))
        #expect(advancedState.currentIndex == 1)
        #expect(revealedState.partialAnswers["card0"]?.contains(0) == true)
    }
}
