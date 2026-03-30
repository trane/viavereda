import Foundation

// MARK: - VocabAnswerResult

/// The result of submitting an answer in a vocabulary session.
public struct VocabAnswerResult: Sendable, Equatable {
    /// Whether the answer was correct
    public let isCorrect: Bool

    /// The correct answer(s) for this card
    public let correctAnswers: [String]

    /// Whether this was a first attempt (during initial pass, not mastery)
    public let isFirstAttempt: Bool

    /// The index of the meaning that was answered (for multi-meaning cards)
    public let meaningIndex: Int?

    public init(
        isCorrect: Bool,
        correctAnswers: [String],
        isFirstAttempt: Bool,
        meaningIndex: Int? = nil
    ) {
        self.isCorrect = isCorrect
        self.correctAnswers = correctAnswers
        self.isFirstAttempt = isFirstAttempt
        self.meaningIndex = meaningIndex
    }
}

// MARK: - VocabSessionCoordinator Protocol

/// Coordinates vocabulary practice sessions with bidirectional flow.
///
/// The session flow is:
/// 1. PT→EN phase: Show Portuguese word, user recalls English meaning(s)
/// 2. PT→EN mastery: Repeat incorrect cards until all correct
/// 3. EN→PT phase: Show English meaning, user recalls Portuguese word
/// 4. EN→PT mastery: Repeat incorrect cards until all correct
/// 5. Complete
public protocol VocabSessionCoordinator: Sendable {
    /// Creates a new session with the given vocabulary cards.
    /// - Parameter cards: The vocabulary cards for this session
    /// - Returns: Initial session state in the ptToEn phase
    func createSession(cards: [VocabCard]) -> VocabSessionState

    /// Submits an answer for the current card.
    /// - Parameters:
    ///   - state: The current session state
    ///   - answer: The user's answer
    ///   - isCorrect: Whether the answer is correct (determined by UI/presenter)
    /// - Returns: Updated session state and answer result
    func submitAnswer(
        state: VocabSessionState,
        answer: String,
        isCorrect: Bool
    ) -> (newState: VocabSessionState, result: VocabAnswerResult)

    /// Advances to the next card or phase.
    /// - Parameter state: The current session state
    /// - Returns: Updated session state with next card or phase
    func advanceToNext(state: VocabSessionState) -> VocabSessionState

    /// Reveals a meaning for progressive unlock on multi-meaning cards.
    /// - Parameters:
    ///   - state: The current session state
    ///   - meaningIndex: The index of the meaning to reveal
    /// - Returns: Updated session state with the meaning marked as revealed
    func revealMeaning(state: VocabSessionState, meaningIndex: Int) -> VocabSessionState
}

// MARK: - DefaultVocabSessionCoordinator

/// Default implementation of VocabSessionCoordinator.
///
/// Manages the bidirectional vocabulary session flow:
/// - PT→EN pass followed by mastery loop for incorrect cards
/// - EN→PT pass followed by mastery loop for incorrect cards
/// - Session completes when all cards are mastered in both directions
public struct DefaultVocabSessionCoordinator: VocabSessionCoordinator {

    public init() {}

    // MARK: - Session Creation

    public func createSession(cards: [VocabCard]) -> VocabSessionState {
        VocabSessionState(
            cards: cards,
            phase: .ptToEn,
            currentIndex: 0,
            incorrectCardIndices: [],
            partialAnswers: [:]
        )
    }

    // MARK: - Answer Submission

    public func submitAnswer(
        state: VocabSessionState,
        answer: String,
        isCorrect: Bool
    ) -> (newState: VocabSessionState, result: VocabAnswerResult) {
        guard let currentCard = state.currentCard else {
            fatalError("submitAnswer called with no current card")
        }

        var newState = state

        // Determine if this is a first attempt (not in mastery phase)
        let isFirstAttempt = state.phase == .ptToEn || state.phase == .enToPt

        // Find the original card index
        let cardIndex = findOriginalCardIndex(state: state)

        // Track incorrect cards
        if !isCorrect {
            newState.incorrectCardIndices.insert(cardIndex)
        } else if state.phase == .masteryPtToEn || state.phase == .masteryEnToPt {
            // Remove from incorrect set if corrected in mastery loop
            newState.incorrectCardIndices.remove(cardIndex)
        }

        // Build correct answers based on phase
        let correctAnswers = buildCorrectAnswers(card: currentCard, phase: state.phase)

        let result = VocabAnswerResult(
            isCorrect: isCorrect,
            correctAnswers: correctAnswers,
            isFirstAttempt: isFirstAttempt,
            meaningIndex: nil
        )

        return (newState, result)
    }

    // MARK: - Navigation

    public func advanceToNext(state: VocabSessionState) -> VocabSessionState {
        var newState = state
        newState.currentIndex += 1

        switch state.phase {
        case .ptToEn:
            newState = handlePtToEnAdvance(newState)

        case .masteryPtToEn:
            newState = handleMasteryPtToEnAdvance(newState, originalState: state)

        case .enToPt:
            newState = handleEnToPtAdvance(newState)

        case .masteryEnToPt:
            newState = handleMasteryEnToPtAdvance(newState, originalState: state)

        case .complete:
            break
        }

        return newState
    }

    // MARK: - Progressive Unlock

    public func revealMeaning(state: VocabSessionState, meaningIndex: Int) -> VocabSessionState {
        guard let currentCard = state.currentCard else {
            return state
        }

        var newState = state
        var revealed = newState.partialAnswers[currentCard.id] ?? []
        revealed.insert(meaningIndex)
        newState.partialAnswers[currentCard.id] = revealed

        return newState
    }

    // MARK: - Private Helpers

    /// Finds the original index of the current card in the full cards array.
    private func findOriginalCardIndex(state: VocabSessionState) -> Int {
        switch state.phase {
        case .ptToEn, .enToPt:
            return state.currentIndex
        case .masteryPtToEn, .masteryEnToPt:
            let sortedIncorrectIndices = state.incorrectCardIndices.sorted()
            return sortedIncorrectIndices[state.currentIndex]
        case .complete:
            return 0
        }
    }

    /// Builds the list of correct answers based on the current phase.
    private func buildCorrectAnswers(card: VocabCard, phase: VocabSessionPhase) -> [String] {
        switch phase {
        case .ptToEn, .masteryPtToEn:
            // PT→EN: correct answers are the English meanings
            return card.meanings.map { $0.english }
        case .enToPt, .masteryEnToPt:
            // EN→PT: correct answer is the Portuguese word
            return [card.portuguese]
        case .complete:
            return []
        }
    }

    /// Handles advancing from the PT→EN phase.
    private func handlePtToEnAdvance(_ state: VocabSessionState) -> VocabSessionState {
        var newState = state

        if newState.currentIndex >= state.cards.count {
            if state.incorrectCardIndices.isEmpty {
                // No errors, move to EN→PT phase
                newState.phase = .enToPt
                newState.currentIndex = 0
            } else {
                // Has errors, enter PT→EN mastery loop
                newState.phase = .masteryPtToEn
                newState.currentIndex = 0
            }
        }

        return newState
    }

    /// Handles advancing in the PT→EN mastery phase.
    private func handleMasteryPtToEnAdvance(
        _ state: VocabSessionState,
        originalState: VocabSessionState
    ) -> VocabSessionState {
        var newState = state
        let effectiveCount = originalState.incorrectCardIndices.count

        if newState.currentIndex >= effectiveCount {
            if newState.incorrectCardIndices.isEmpty {
                // All PT→EN cards mastered, move to EN→PT phase
                newState.phase = .enToPt
                newState.currentIndex = 0
            } else {
                // Still has errors, loop again
                newState.currentIndex = 0
            }
        }

        return newState
    }

    /// Handles advancing from the EN→PT phase.
    private func handleEnToPtAdvance(_ state: VocabSessionState) -> VocabSessionState {
        var newState = state

        if newState.currentIndex >= state.cards.count {
            if state.incorrectCardIndices.isEmpty {
                // No errors, session complete
                newState.phase = .complete
            } else {
                // Has errors, enter EN→PT mastery loop
                newState.phase = .masteryEnToPt
                newState.currentIndex = 0
            }
        }

        return newState
    }

    /// Handles advancing in the EN→PT mastery phase.
    private func handleMasteryEnToPtAdvance(
        _ state: VocabSessionState,
        originalState: VocabSessionState
    ) -> VocabSessionState {
        var newState = state
        let effectiveCount = originalState.incorrectCardIndices.count

        if newState.currentIndex >= effectiveCount {
            if newState.incorrectCardIndices.isEmpty {
                // All cards mastered, session complete
                newState.phase = .complete
            } else {
                // Still has errors, loop again
                newState.currentIndex = 0
            }
        }

        return newState
    }
}
