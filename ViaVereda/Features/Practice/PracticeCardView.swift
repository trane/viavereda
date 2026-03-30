import SwiftUI
import ViaVeredaCore

struct PracticeCardView: View {
    @Environment(\.theme) var theme
    let card: ConjugationCard
    let person: Person
    let subjectVariant: String
    let onAnswer: (String) -> Void

    @State private var userAnswer: String = ""
    @FocusState private var isTextFieldFocused: Bool

    var body: some View {
        VStack(spacing: 24) {
            // Tense indicator
            Text(LocalizedStringKey("tense." + card.tense.rawValue))
                .font(.subheadline.weight(.medium))
                .foregroundStyle(theme.secondaryText)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color(.systemGray5))
                .clipShape(Capsule())

            // Infinitive verb
            Text(card.infinitive)
                .font(.title.weight(.bold))
                .foregroundStyle(theme.primary)

            // Question with subject variant and blank
            Text(questionTextWithBlank)
                .font(.title2)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            Spacer()

            // Text input
            typingInput
        }
        .padding()
        .frame(maxWidth: 600)
    }

    private var questionTextWithBlank: String {
        // Replace ____ with (subject) ____
        let template = card.sentenceTemplate
        // if the sentence begins with ____, then capitalize the subjectVariant
        let capitalizedSubjectVariant = card.sentenceTemplate.hasPrefix("____") ? "\(subjectVariant.capitalized)" : subjectVariant
        return template.replacingOccurrences(of: "____", with: "\(capitalizedSubjectVariant) ____")
    }

    private var typingInput: some View {
        VStack(spacing: 16) {
            TextField("answer.placeholder", text: $userAnswer)
                .textFieldStyle(.roundedBorder)
                .font(.title3)
                .multilineTextAlignment(.center)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .focused($isTextFieldFocused)
                .onSubmit {
                    if !userAnswer.isEmpty {
                        onAnswer(userAnswer)
                    }
                }
                .accessibilityIdentifier("answerTextField")

            Button {
                onAnswer(userAnswer)
            } label: {
                Text("answer.submit")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(userAnswer.isEmpty ? Color.gray : theme.primary)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .disabled(userAnswer.isEmpty)
            .accessibilityIdentifier("submitAnswerButton")
        }
        .onAppear {
            isTextFieldFocused = true
        }
    }
}

#Preview {
    PracticeCardView(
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
                .eu: "falo",
                .voce_ele_ela: "fala",
                .nos: "falamos",
                .voces_eles_elas: "falam"
            ]
        ),
        person: .eu,
        subjectVariant: "eu"
    ) { answer in
        print("Answered: \(answer)")
    }
}
