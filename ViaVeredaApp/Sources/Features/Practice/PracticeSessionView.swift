import SwiftUI
import ViaVeredaCore
import ViaVeredaUI

struct PracticeSessionView: View {
    @Environment(AppDependencies.self) private var dependencies
    @Environment(NavigationRouter.self) private var router: NavigationRouter?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) var theme
    @State private var viewModel: PracticeSessionViewModel?
    @State private var vocabViewModel: VocabPracticeSessionViewModel?
    @State private var showQuitConfirmation = false

    let cards: [AnyCard]

    /// Extract conjugation cards from AnyCard array
    private var conjugationCards: [ConjugationCard] {
        cards.compactMap { anyCard in
            if case .conjugation(let card) = anyCard {
                return card
            }
            return nil
        }
    }

    /// Extract vocabulary cards from AnyCard array
    private var vocabularyCards: [VocabCard] {
        cards.compactMap { anyCard in
            if case .vocabulary(let card) = anyCard {
                return card
            }
            return nil
        }
    }

    /// Check if this is a vocabulary session
    private var isVocabularySession: Bool {
        guard let first = cards.first else { return false }
        if case .vocabulary = first { return true }
        return false
    }

    /// Unified dismiss action that uses router if available, falls back to dismiss
    private func dismissView() {
        if let router {
            router.pop()
        } else {
            dismiss()
        }
    }

    /// Convert ViewModel state to HUD state
    private func hudState(for vmState: PracticeSessionViewModel.State) -> PracticeHUDState {
        switch vmState {
        case .answering:
            return .typing
        case .showingResult(_, _, _, _, let isCorrect):
            return .verified(isCorrect: isCorrect)
        case .completed:
            return .typing // This won't be displayed since we show SessionCompleteView
        }
    }

    /// Extract userAnswer from ViewModel state
    private func userAnswer(for vmState: PracticeSessionViewModel.State) -> String {
        if case .showingResult(_, _, _, let answer, _) = vmState {
            return answer
        }
        return ""
    }

    /// Current progress for either conjugation or vocab sessions
    private var currentProgress: Double {
        if isVocabularySession {
            return vocabViewModel?.progress ?? 0
        } else {
            return viewModel?.progress ?? 0
        }
    }

    /// Whether either view model is ready
    private var hasViewModel: Bool {
        if isVocabularySession {
            return vocabViewModel != nil
        } else {
            return viewModel != nil
        }
    }

    /// Whether either session is complete
    private var isSessionComplete: Bool {
        if isVocabularySession {
            return vocabViewModel?.isComplete == true
        } else {
            return viewModel?.isComplete == true
        }
    }

    // MARK: - Vocabulary Content

    @ViewBuilder
    private var vocabularyContent: some View {
        if let vm = vocabViewModel {
            switch vm.state {
            case .answering:
                if let card = vm.currentCard {
                    VocabCardView(
                        card: card,
                        direction: vm.currentDirection,
                        hudState: .typing,
                        userAnswer: "",
                        isSpeaking: vm.isSpeaking,
                        onSubmitAnswer: { answer in
                            Task {
                                await vm.submitAnswer(answer)
                            }
                        },
                        onContinue: {
                            Task {
                                await vm.continueToNext()
                            }
                        },
                        onSpeak: { text in
                            vm.speak(text)
                        }
                    )
                }

            case .showingResult(let card, let direction, let userAnswer, let isCorrect):
                VocabCardView(
                    card: card,
                    direction: direction,
                    hudState: .verified(isCorrect: isCorrect),
                    userAnswer: userAnswer,
                    isSpeaking: vm.isSpeaking,
                    onSubmitAnswer: { _ in },
                    onContinue: {
                        Task {
                            await vm.continueToNext()
                        }
                    },
                    onSpeak: { text in
                        vm.speak(text)
                    }
                )

            // Multi-context states
            case .multiContextAnswering(let card, let direction, _),
                 .multiContextShowingResult(let card, let direction, _, _, _),
                 .multiContextComplete(let card, let direction, _):
                MultiContextVocabCardView(
                    word: card.portuguese,
                    direction: direction,
                    cefrLevel: card.cefrLevel,
                    contexts: vm.currentContexts,
                    state: vm.multiContextState,
                    completedContexts: vm.completedContexts,
                    userAnswer: vm.currentUserAnswer,
                    onSubmitAnswer: { answer in
                        Task {
                            await vm.submitAnswer(answer)
                        }
                    },
                    onContinue: {
                        Task {
                            await vm.continueToNext()
                        }
                    },
                    onRevealExample: { _ in
                        // Example reveal is handled internally by the view
                    }
                )

            case .completed:
                if let sessionState = vm.completionSessionState {
                    SessionCompleteView(
                        sessionState: sessionState,
                        onPracticeMore: {
                            dismissView()
                        },
                        onDone: {
                            dismissView()
                        }
                    )
                }
            }
        } else {
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    // MARK: - Conjugation Content

    @ViewBuilder
    private var conjugationContent: some View {
        if let vm = viewModel {
            switch vm.state {
            case .answering:
                if let card = vm.currentCard,
                   let person = vm.currentPerson {
                    PracticeHUDView(
                        card: card,
                        person: person,
                        subjectVariant: vm.currentSubjectVariant ?? "",
                        hudState: hudState(for: vm.state),
                        userAnswer: "",
                        onSubmitAnswer: { answer in
                            Task {
                                await vm.submitAnswer(answer)
                            }
                        },
                        onContinue: {
                            Task {
                                await vm.continueToNext()
                            }
                        }
                    )
                }

            case .showingResult(let card, let person, let subjectVariant, let userAnswer, let isCorrect):
                PracticeHUDView(
                    card: card,
                    person: person,
                    subjectVariant: subjectVariant,
                    hudState: .verified(isCorrect: isCorrect),
                    userAnswer: userAnswer,
                    onSubmitAnswer: { _ in },
                    onContinue: {
                        Task {
                            await vm.continueToNext()
                        }
                    }
                )

            case .completed:
                if let sessionState = vm.sessionState {
                    SessionCompleteView(
                        sessionState: sessionState,
                        onPracticeMore: {
                            dismissView()
                        },
                        onDone: {
                            dismissView()
                        }
                    )
                }
            }
        } else {
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Progress bar at screen edge (thin green line)
            if hasViewModel {
                GeometryReader { geometry in
                    Rectangle()
                        .fill(theme.primary)
                        .frame(width: geometry.size.width * currentProgress, height: 3)
                }
                .frame(height: 3)
                .accessibilityIdentifier("practiceProgress")
            }

            // Main content area with artwork visible at top
            GeometryReader { geometry in
                VStack(spacing: 0) {
                    // Top ~20% margin where artwork is visible
                    Spacer()
                        .frame(height: geometry.size.height * 0.15)

                    // Main content
                    Group {
                        if isVocabularySession {
                            vocabularyContent
                        } else {
                            conjugationContent
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                }
            }
        }
        .background {
            BackgroundView()
        }
        .navigationBarBackButtonHidden()
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                GlassCloseButton {
                    if isSessionComplete {
                        dismissView()
                    } else {
                        showQuitConfirmation = true
                    }
                }
                .accessibilityIdentifier("exitPracticeButton")
            }
        }
        .confirmationDialog(
            Text("practice.quit.title"),
            isPresented: $showQuitConfirmation,
            titleVisibility: .visible
        ) {
            Button(role: .destructive) {
                dismissView()
            } label: {
                Text("practice.quit.confirm")
            }
            Button(role: .cancel) {
            } label: {
                Text("practice.quit.cancel")
            }
        }
        .task {
            if isVocabularySession {
                // Load vocabulary session
                if vocabViewModel == nil {
                    vocabViewModel = dependencies.makeVocabPracticeSessionViewModel()
                }
                await vocabViewModel?.loadSession(cards: vocabularyCards)
            } else {
                // Load conjugation session
                if viewModel == nil {
                    viewModel = dependencies.makePracticeSessionViewModel()
                }
                await viewModel?.loadSession(cards: conjugationCards)
            }
        }
    }
}

#Preview {
    NavigationStack {
        PracticeSessionView(cards: [])
            .environment(try! AppDependencies())
    }
}
