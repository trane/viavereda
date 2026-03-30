import SwiftUI
import ViaVeredaCore

struct PracticeSessionView: View {
    @Environment(AppDependencies.self) private var dependencies
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) var theme
    @State private var viewModel: PracticeSessionViewModel?
    @State private var showQuitConfirmation = false

    let cards: [ConjugationCard]

    var body: some View {
        VStack(spacing: 0) {
            // Phase-aware progress
            if let vm = viewModel {
                VStack(spacing: 8) {
                    ProgressView(value: vm.progress)
                        .tint(theme.primary)
                        .accessibilityIdentifier("practiceProgress")

                    progressText(for: vm)
                        .font(.caption)
                        .foregroundStyle(theme.secondaryText)
                }
                .padding()
            } else {
                ProgressView(value: 0)
                    .tint(theme.primary)
                    .padding()
                    .accessibilityIdentifier("practiceProgress")
            }

            // Main content
            Group {
                if let vm = viewModel {
                    switch vm.state {
                    case .answering:
                        if let card = vm.currentCard, let person = vm.currentPerson {
                            PracticeCardView(
                                card: card,
                                person: person,
                                subjectVariant: vm.currentSubjectVariant ?? ""
                            ) { answer in
                                vm.submitAnswer(answer)
                            }
                        }

                    case .showingResult(let card, let person, _, let userAnswer, let isCorrect):
                        PracticeResultView(
                            card: card,
                            person: person,
                            userAnswer: userAnswer,
                            isCorrect: isCorrect
                        ) {
                            vm.continueToNext()
                        }

                    case .completed:
                        if let sessionState = vm.sessionState {
                            SessionCompleteView(
                                sessionState: sessionState,
                                onPracticeMore: {
                                    dismiss()
                                    // Parent view will handle loading new session
                                },
                                onDone: {
                                    dismiss()
                                }
                            )
                        }
                    }
                } else {
                    ProgressView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .navigationBarBackButtonHidden()
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button {
                    if viewModel?.isComplete == true {
                        dismiss()
                    } else {
                        showQuitConfirmation = true
                    }
                } label: {
                    Image(systemName: "xmark")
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
                dismiss()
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

    @ViewBuilder
    private func progressText(for vm: PracticeSessionViewModel) -> some View {
        if let sessionState = vm.sessionState {
            switch sessionState.phase {
            case .initialPass:
                let current = min(vm.currentIndex + 1, sessionState.cards.count)
                Text("practice.progress.card \(current) \(sessionState.cards.count)")
            case .masteryLoop:
                let count = sessionState.incorrectCardIndices.count
                // If we're showing the result of the last card, count might be 0
                let displayCount = max(1, count)
                let current = min(vm.currentIndex + 1, displayCount)
                Text("practice.progress.review \(current) \(displayCount)")
            case .complete:
                Text("practice.progress.complete")
            }
        }
    }

}

#Preview {
    NavigationStack {
        PracticeSessionView(cards: [])
    }
}
