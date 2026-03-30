import SwiftUI
import ViaVeredaCore

struct PracticeResultView: View {
    @Environment(\.theme) var theme
    let card: ConjugationCard
    let person: Person
    let userAnswer: String
    let isCorrect: Bool
    let onContinue: () -> Void

    private var correctAnswer: String {
        card.correctAnswer(for: person)
    }

    var body: some View {
        VStack(spacing: 24) {
            // Result indicator
            Image(systemName: isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                .font(.system(size: 64))
                .foregroundStyle(isCorrect ? theme.success : theme.error)
                .accessibilityIdentifier(isCorrect ? "correctIcon" : "incorrectIcon")

            // Full sentence with answer filled in
            Text(card.sentenceTemplate.replacingOccurrences(of: "____", with: correctAnswer))
                .font(.title2)
                .multilineTextAlignment(.center)

            // Show correct answer if wrong
            if !isCorrect {
                VStack(spacing: 8) {
                    Text("result.your.answer")
                        .font(.subheadline)
                        .foregroundStyle(theme.secondaryText)
                    Text(userAnswer)
                        .font(.body)
                        .strikethrough()
                        .foregroundStyle(theme.error)

                    Text("result.correct.answer")
                        .font(.subheadline)
                        .foregroundStyle(theme.secondaryText)
                        .padding(.top, 8)
                    Text(correctAnswer)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(theme.success)
                }
                .padding()
                .background(Color(.systemGray6))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }

            Spacer()

            // Continue button
            Button {
                onContinue()
            } label: {
                Text("result.continue")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(theme.primary)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .accessibilityIdentifier("continueButton")
        }
        .padding()
        .frame(maxWidth: 600)
        .background(isCorrect ? theme.success.opacity(0.1) : theme.error.opacity(0.1))
    }
}

#Preview("Correct") {
    PracticeResultView(
        card: ConjugationCard(
            id: "falar-presente",
            verbId: "falar",
            infinitive: "falar",
            tense: .presente,
            cefrLevel: .a1,
            isIrregular: false,
            isReflexive: false,
            sentenceTemplate: "____ português todos os dias.",
            conjugations: [
                Person.eu: "falo",
                Person.voce_ele_ela: "fala",
                Person.nos: "falamos",
                Person.voces_eles_elas: "falam"
            ]
        ),
        person: Person.eu,
        userAnswer: "falo",
        isCorrect: true
    ) {}
}

#Preview("Incorrect") {
    PracticeResultView(
        card: ConjugationCard(
            id: "falar-presente",
            verbId: "falar",
            infinitive: "falar",
            tense: .presente,
            cefrLevel: .a1,
            isIrregular: false,
            isReflexive: false,
            sentenceTemplate: "____ português todos os dias.",
            conjugations: [
                Person.eu: "falo",
                Person.voce_ele_ela: "fala",
                Person.nos: "falamos",
                Person.voces_eles_elas: "falam"
            ]
        ),
        person: Person.eu,
        userAnswer: "falar",
        isCorrect: false
    ) {}
}
