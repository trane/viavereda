import SwiftUI
import ViaVeredaCore
import ViaVeredaUI

struct SessionCompleteView: View {
    @Environment(\.theme) var theme
    let sessionState: SessionState
    let onPracticeMore: () -> Void
    let onDone: () -> Void

    private var totalCards: Int {
        sessionState.cards.count
    }

    /// Total number of first attempts (may differ from card count for vocab sessions)
    private var totalAttempts: Int {
        sessionState.firstAttemptResults.count
    }

    private var initialPassCorrect: Int {
        sessionState.firstAttemptResults.filter { $0.isCorrect }.count
    }

    private var cardsNeededReview: Int {
        sessionState.firstAttemptResults.filter { !$0.isCorrect }.count
    }

    var body: some View {
        VStack(spacing: 32) {
            // Success icon
            Image(systemName: "star.circle.fill")
                .font(.system(size: 80))
                .foregroundStyle(theme.secondary)
                .accessibilityIdentifier("completionIcon")

            // Title
            Text("session.complete")
                .font(.largeTitle.weight(.bold))

            // Stats
            VStack(spacing: 16) {
                StatRow(
                    label: "session.stats.mastered",
                    value: "\(totalCards)",
                    icon: "checkmark.circle.fill"
                )

                StatRow(
                    label: "session.stats.accuracy",
                    value: "\(initialPassCorrect)/\(totalAttempts)",
                    icon: "target"
                )

                if cardsNeededReview > 0 {
                    StatRow(
                        label: "session.stats.reviewed",
                        value: "\(cardsNeededReview)",
                        icon: "arrow.triangle.2.circlepath"
                    )
                }
            }
            .padding()
            .background(Color(.systemGray6))
            .clipShape(RoundedRectangle(cornerRadius: 16))

            Spacer()

            // Action buttons
            VStack(spacing: 12) {
                Button {
                    onPracticeMore()
                } label: {
                    Text("session.practice.more")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(theme.primary)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .accessibilityIdentifier("practiceMoreButton")

                Button {
                    onDone()
                } label: {
                    Text("session.done")
                        .font(.body.weight(.medium))
                        .foregroundStyle(theme.primary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(Color(.systemGray6))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .accessibilityIdentifier("doneButton")
            }
        }
        .padding()
        .frame(maxWidth: 600)
    }
}

struct StatRow: View {
    @Environment(\.theme) var theme
    let label: LocalizedStringKey
    let value: String
    let icon: String

    var body: some View {
        HStack {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(theme.primary)
                .frame(width: 32)

            Text(label)
                .font(.body)

            Spacer()

            Text(value)
                .font(.body.weight(.semibold))
                .foregroundStyle(theme.text)
        }
    }
}

#Preview {
    SessionCompleteView(
        sessionState: SessionState(
            cards: [
                ConjugationCard(
                    id: "falar-presente",
                    verbId: "falar",
                    infinitive: "falar",
                    tense: .presente,
                    cefrLevel: .a1,
                    isIrregular: false,
                    isReflexive: false,
                    sentenceTemplate: "____ português todos os dias.",
                    conjugations: [
                        .eu: "falo",
                        .voce_ele_ela: "fala",
                        .nos: "falamos",
                        .voces_eles_elas: "falam"
                    ]
                )
            ],
            cardRecords: [:],
            phase: .complete,
            currentIndex: 1,
            firstAttemptResults: [
                CardResult(
                    cardId: "falar-presente",
                    cardIndex: 0,
                    person: .eu,
                    subjectVariant: "eu",
                    userAnswer: "falo",
                    correctAnswer: "falo",
                    isCorrect: true,
                    isFirstAttempt: true,
                    timestamp: Date()
                )
            ],
            incorrectCardIndices: []
        ),
        onPracticeMore: {},
        onDone: {}
    )
}
