import SwiftUI
import ViaVeredaCore
import ViaVeredaUI

struct PracticeSessionView: View {
    @Environment(AppDependencies.self) private var dependencies
    @Environment(NavigationRouter.self) private var router: NavigationRouter?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) var theme
    @State private var viewModel: PracticeSessionViewModel?
    @State private var showQuitConfirmation = false

    let cards: [ConjugationCard]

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

    var body: some View {
        VStack(spacing: 0) {
            // Progress bar at screen edge (thin green line)
            if let vm = viewModel {
                GeometryReader { geometry in
                    Rectangle()
                        .fill(theme.primary)
                        .frame(width: geometry.size.width * vm.progress, height: 3)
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
                                            // Parent view will handle loading new session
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
                Button {
                    if viewModel?.isComplete == true {
                        dismissView()
                    } else {
                        showQuitConfirmation = true
                    }
                } label: {
                    Image(systemName: "xmark")
                        .foregroundStyle(.white)
                        .padding(8)
                        .background(.ultraThinMaterial, in: Circle())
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
            if viewModel == nil {
                viewModel = dependencies.makePracticeSessionViewModel()
            }
            await viewModel?.loadSession(cards: cards)
        }
    }
}

#Preview {
    NavigationStack {
        PracticeSessionView(cards: [])
            .environment(try! AppDependencies())
    }
}
