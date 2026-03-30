import SwiftUI
import ViaVeredaCore
import ViaVeredaUI

// MARK: - State Machine

enum PracticeHUDState: Equatable {
    case typing
    case verified(isCorrect: Bool)
}

// MARK: - PracticeHUDView

struct PracticeHUDView: View {
    @Environment(\.theme) var theme
    @Environment(AppDependencies.self) private var dependencies

    let card: ConjugationCard
    let person: Person
    let subjectVariant: String
    let hudState: PracticeHUDState
    let userAnswer: String
    let onSubmitAnswer: (String) -> Void
    let onContinue: () -> Void
    var onReportIssue: ((CardIssueReport) -> Void)?

    @State private var inputText: String = ""
    @State private var isShowingTranslation: Bool = false
    @State private var showTenseModal: Bool = false
    @State private var showReportSheet: Bool = false
    @FocusState private var isInputFocused: Bool

    private var correctAnswer: String {
        card.correctAnswer(for: person)
    }

    var body: some View {
        VStack(spacing: 20) {
            // Header: verb - person - tense
            PracticeHUDHeaderView(
                infinitive: card.infinitive,
                person: person,
                tense: card.tense,
                onTenseTap: {
                    showTenseModal = true
                }
            )

            // Scene setting (if available)
            if let sceneSetting = card.sceneSetting {
                PracticeSceneSettingView(sceneSetting: sceneSetting)
            }

            // Sentence display (tappable for translation)
            PracticeSentenceView(
                sentenceTemplate: card.sentenceTemplate,
                subjectVariant: subjectVariant,
                translationNatural: card.translationNatural,
                hudState: hudState,
                userAnswer: userAnswer,
                correctAnswer: correctAnswer,
                isShowingTranslation: isShowingTranslation,
                onTap: {
                    withAnimation(.spring(duration: 0.2)) {
                        isShowingTranslation.toggle()
                    }
                }
            )

            Spacer(minLength: 16)

            // Input area (only in typing state)
            if case .typing = hudState {
                PracticeInputView(
                    inputText: $inputText,
                    isInputFocused: $isInputFocused,
                    onSubmit: {
                        submitAnswer()
                    }
                )
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            }

            // Action button
            PracticeActionButton(
                hudState: hudState,
                isInputEmpty: inputText.isEmpty,
                onAction: {
                    switch hudState {
                    case .typing:
                        submitAnswer()
                    case .verified:
                        onContinue()
                    }
                }
            )

            // Report issue button (only in verified state)
            if case .verified = hudState {
                Button {
                    showReportSheet = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "flag")
                            .font(.subheadline)
                        Text("result.report.problem")
                            .font(.subheadline)
                    }
                    .foregroundStyle(theme.secondaryText)
                }
                .accessibilityIdentifier("reportProblemButton")
                .padding(.top, 8)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 24)
        .padding(.bottom, 16)
        .background(
            UnevenRoundedRectangle(
                topLeadingRadius: 24,
                topTrailingRadius: 24
            )
            .fill(.ultraThinMaterial)
        )
        .animation(.spring(duration: 0.2), value: hudState)
        .onAppear {
            // Auto-focus the input
            if case .typing = hudState {
                isInputFocused = true
            }
        }
        .onChange(of: hudState) { _, newState in
            switch newState {
            case .typing:
                inputText = ""
                isShowingTranslation = false
                isInputFocused = true
            case .verified(let isCorrect):
                isInputFocused = false
                triggerHaptic(isCorrect: isCorrect)
            }
        }
        .inspectableSheet(isPresented: $showTenseModal) {
            TenseExplanationModal(tense: card.tense)
        }
        .inspectableSheet(isPresented: $showReportSheet) {
            ReportIssueSheet(
                cardId: card.id,
                cardType: card.cardType,
                onSubmit: { report in
                    onReportIssue?(report)
                    showReportSheet = false
                },
                onCancel: {
                    showReportSheet = false
                }
            )
        }
    }

    private func submitAnswer() {
        guard !inputText.isEmpty else { return }
        onSubmitAnswer(inputText)
    }

    private func triggerHaptic(isCorrect: Bool) {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(isCorrect ? .success : .error)
    }
}

// MARK: - PracticeHUDHeaderView

struct PracticeHUDHeaderView: View {
    @Environment(\.theme) var theme

    let infinitive: String
    let person: Person
    let tense: Tense
    let onTenseTap: () -> Void

    private var personDisplayName: String {
        switch person {
        case .eu: return "1a singular"
        case .voce_ele_ela: return "3a singular"
        case .nos: return "1a plural"
        case .voces_eles_elas: return "3a plural"
        }
    }

    var body: some View {
        HStack(spacing: 8) {
            Text(infinitive)
                .font(.body.weight(.bold))
                .foregroundStyle(theme.primary)
                .layoutPriority(1)

            Text("\u{2022}")
                .foregroundStyle(theme.secondaryText)

            Text(personDisplayName)
                .font(.body)
                .foregroundStyle(theme.text)

            Text("\u{2022}")
                .foregroundStyle(theme.secondaryText)

            Button {
                onTenseTap()
            } label: {
                HStack(spacing: 4) {
                    Text(tense.displayName)
                        .font(.body)
                        .foregroundStyle(theme.text)
                        .lineLimit(nil)
                        .multilineTextAlignment(.trailing)
                    Image(systemName: "info.circle")
                        .font(.caption)
                        .foregroundStyle(theme.primary)
                }
            }
            .accessibilityIdentifier("tenseButton")
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityIdentifier("hudHeader")
    }
}

// MARK: - PracticeSceneSettingView

struct PracticeSceneSettingView: View {
    @Environment(\.theme) var theme

    let sceneSetting: String

    var body: some View {
        Text("\"\(sceneSetting)\"")
            .font(.subheadline)
            .italic()
            .foregroundStyle(theme.secondaryText)
            .multilineTextAlignment(.center)
            .accessibilityIdentifier("sceneSettingText")
    }
}

// MARK: - PracticeSentenceView

struct PracticeSentenceView: View {
    @Environment(\.theme) var theme

    let sentenceTemplate: String
    let subjectVariant: String
    let translationNatural: String?
    let hudState: PracticeHUDState
    let userAnswer: String
    let correctAnswer: String
    let isShowingTranslation: Bool
    let onTap: () -> Void

    private var parsedSentence: (before: String, after: String) {
        let parts = sentenceTemplate.components(separatedBy: "____")
        return (
            before: parts[0],
            after: parts.count > 1 ? parts[1] : ""
        )
    }

    private var beforeText: String {
        var before = parsedSentence.before
        // Insert subject variant before the blank if it starts at the beginning
        if before.isEmpty || before.last == " " {
            let capitalizedSubject = before.isEmpty ? subjectVariant.capitalized : subjectVariant
            before += capitalizedSubject + " "
        }
        return before
    }

    private var typingAttributedSentence: AttributedString {
        var result = AttributedString(beforeText)
        result.foregroundColor = theme.text

        var blank = AttributedString("____")
        blank.foregroundColor = theme.secondaryText
        result.append(blank)

        var after = AttributedString(parsedSentence.after)
        after.foregroundColor = theme.text
        result.append(after)
        return result
    }

    private var verifiedCorrectAttributedSentence: AttributedString {
        var result = AttributedString(beforeText)
        result.foregroundColor = theme.text

        var correct = AttributedString(correctAnswer)
        correct.foregroundColor = theme.success
        correct.inlinePresentationIntent = .stronglyEmphasized
        result.append(correct)

        var after = AttributedString(parsedSentence.after)
        after.foregroundColor = theme.text
        result.append(after)
        return result
    }

    private var verifiedIncorrectAttributedSentence: AttributedString {
        var result = AttributedString(beforeText)
        result.foregroundColor = theme.text

        var wrong = AttributedString(userAnswer)
        wrong.foregroundColor = theme.error
        wrong.strikethroughStyle = .single
        result.append(wrong)

        var space = AttributedString(" ")
        result.append(space)

        var correct = AttributedString(correctAnswer)
        correct.foregroundColor = theme.success
        correct.inlinePresentationIntent = .stronglyEmphasized
        result.append(correct)

        var after = AttributedString(parsedSentence.after)
        after.foregroundColor = theme.text
        result.append(after)
        return result
    }

    var body: some View {
        Button {
            if translationNatural != nil {
                onTap()
            }
        } label: {
            Group {
                if isShowingTranslation {
                    translationContent
                } else {
                    switch hudState {
                    case .typing:
                        Text(typingAttributedSentence)
                            .accessibilityIdentifier("sentenceTyping")
                    case .verified(let isCorrect):
                        if isCorrect {
                            Text(verifiedCorrectAttributedSentence)
                                .accessibilityIdentifier("sentenceCorrect")
                        } else {
                            Text(verifiedIncorrectAttributedSentence)
                                .accessibilityIdentifier("sentenceIncorrect")
                        }
                    }
                }
            }
            .font(.title3)
            .multilineTextAlignment(.center)
            .minimumScaleFactor(0.7)
            .frame(minHeight: 60)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("sentenceButton")
    }

    @ViewBuilder
    private var translationContent: some View {
        if let translation = translationNatural {
            Text(translation)
                .foregroundStyle(theme.secondaryText)
                .italic()
                .accessibilityIdentifier("translationText")
        }
    }
}

// MARK: - PracticeInputView

struct PracticeInputView: View {
    @Environment(\.theme) var theme

    @Binding var inputText: String
    var isInputFocused: FocusState<Bool>.Binding
    let onSubmit: () -> Void

    var body: some View {
        TextField("answer.placeholder", text: $inputText)
            .textFieldStyle(.roundedBorder)
            .font(.title3)
            .multilineTextAlignment(.center)
            .autocorrectionDisabled()
            .textInputAutocapitalization(.never)
            .focused(isInputFocused)
            .onSubmit {
                if !inputText.isEmpty {
                    onSubmit()
                }
            }
            .accessibilityIdentifier("answerTextField")
    }
}

// MARK: - PracticeActionButton

struct PracticeActionButton: View {
    @Environment(\.theme) var theme

    let hudState: PracticeHUDState
    let isInputEmpty: Bool
    let onAction: () -> Void

    private var buttonText: LocalizedStringKey {
        switch hudState {
        case .typing:
            return "answer.submit"
        case .verified:
            return "result.continue"
        }
    }

    private var isDisabled: Bool {
        if case .typing = hudState {
            return isInputEmpty
        }
        return false
    }

    var body: some View {
        Button {
            onAction()
        } label: {
            Text(buttonText)
                .font(.body.weight(.semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(isDisabled ? Color.gray : theme.primary)
                .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .disabled(isDisabled)
        .accessibilityIdentifier(hudState == .typing ? "submitAnswerButton" : "continueButton")
    }
}

// MARK: - Previews

#Preview("Typing State") {
    ZStack {
        BackgroundView()

        VStack {
            Spacer()

            PracticeHUDView(
                card: ConjugationCard(
                    id: "falar-presente",
                    verbId: "falar",
                    infinitive: "falar",
                    tense: .presente,
                    cefrLevel: .a1,
                    isIrregular: false,
                    isReflexive: false,
                    sentenceTemplate: "____ portugues todos os dias.",
                    conjugations: [
                        .eu: "falo",
                        .voce_ele_ela: "fala",
                        .nos: "falamos",
                        .voces_eles_elas: "falam"
                    ],
                    sceneSetting: "Praticando no dia a dia",
                    translationNatural: "I speak Portuguese every day."
                ),
                person: .eu,
                subjectVariant: "eu",
                hudState: .typing,
                userAnswer: "",
                onSubmitAnswer: { _ in },
                onContinue: {}
            )
        }
    }
    .ignoresSafeArea()
}

#Preview("Verified Correct") {
    ZStack {
        BackgroundView()

        VStack {
            Spacer()

            PracticeHUDView(
                card: ConjugationCard(
                    id: "falar-presente",
                    verbId: "falar",
                    infinitive: "falar",
                    tense: .presente,
                    cefrLevel: .a1,
                    isIrregular: false,
                    isReflexive: false,
                    sentenceTemplate: "____ portugues todos os dias.",
                    conjugations: [
                        .eu: "falo",
                        .voce_ele_ela: "fala",
                        .nos: "falamos",
                        .voces_eles_elas: "falam"
                    ],
                    sceneSetting: "Praticando no dia a dia",
                    translationNatural: "I speak Portuguese every day."
                ),
                person: .eu,
                subjectVariant: "eu",
                hudState: .verified(isCorrect: true),
                userAnswer: "falo",
                onSubmitAnswer: { _ in },
                onContinue: {}
            )
        }
    }
    .ignoresSafeArea()
}

#Preview("Verified Incorrect") {
    ZStack {
        BackgroundView()

        VStack {
            Spacer()

            PracticeHUDView(
                card: ConjugationCard(
                    id: "falar-presente",
                    verbId: "falar",
                    infinitive: "falar",
                    tense: .presente,
                    cefrLevel: .a1,
                    isIrregular: false,
                    isReflexive: false,
                    sentenceTemplate: "____ portugues todos os dias.",
                    conjugations: [
                        .eu: "falo",
                        .voce_ele_ela: "fala",
                        .nos: "falamos",
                        .voces_eles_elas: "falam"
                    ],
                    sceneSetting: "Praticando no dia a dia",
                    translationNatural: "I speak Portuguese every day."
                ),
                person: .eu,
                subjectVariant: "eu",
                hudState: .verified(isCorrect: false),
                userAnswer: "falar",
                onSubmitAnswer: { _ in },
                onContinue: {}
            )
        }
    }
    .ignoresSafeArea()
}

