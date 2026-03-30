import SwiftUI
import ViaVeredaCore
import ViaVeredaUI

// MARK: - State Machine

enum VocabCardState: Equatable {
    case typing
    case verified(isCorrect: Bool)
}

// MARK: - VocabCardView

/// A card view for vocabulary practice supporting both PT→EN and EN→PT directions.
/// - PT→EN: Shows Portuguese word with article, expects English translation
/// - EN→PT: Shows English meaning(s), expects Portuguese word with article
struct VocabCardView: View {
    @Environment(\.theme) var theme

    let card: VocabCard
    let direction: VocabReviewDirection
    let hudState: VocabCardState
    let userAnswer: String
    let isSpeaking: Bool
    let onSubmitAnswer: (String) -> Void
    let onContinue: () -> Void
    let onSpeak: (String) -> Void

    @State private var inputText: String = ""
    @State private var isExampleRevealed: Bool = false
    @FocusState private var isInputFocused: Bool

    /// First available example sentence that doesn't contain the answer word or its variants.
    /// This prevents giving away the answer (e.g., showing "rédeas" in an example for "rédea").
    ///
    /// Returns nil for EN→PT direction since Portuguese example sentences would reveal the answer.
    private var exampleSentence: String? {
        // For EN→PT, don't show examples - they're in Portuguese and would reveal the answer
        guard direction == .ptToEn else { return nil }

        // Find examples that don't contain the base word or its variants
        for meaning in card.meanings {
            for example in meaning.examples {
                if !exampleContainsAnswerVariant(example, baseWord: card.baseWord) {
                    return example
                }
            }
        }
        // Fallback: return first example if all contain the word
        return card.meanings.first(where: { !$0.examples.isEmpty })?.examples.first
    }

    /// Checks if an example sentence contains the answer word or any of its morphological variants.
    /// Catches plural forms, verb conjugations, and other common Portuguese variations.
    private func exampleContainsAnswerVariant(_ example: String, baseWord: String) -> Bool {
        let lowerExample = example.lowercased()
        let lowerBase = baseWord.lowercased()

        // Check exact match first
        if lowerExample.contains(lowerBase) { return true }

        // Generate common Portuguese morphological variants
        let variants = generatePortugueseVariants(lowerBase)
        for variant in variants {
            if lowerExample.contains(variant) { return true }
        }

        return false
    }

    /// Generates common Portuguese morphological variants of a word.
    /// Handles plurals, verb conjugations, and other common patterns.
    private func generatePortugueseVariants(_ word: String) -> [String] {
        var variants: [String] = []

        // Common plural patterns
        // -a → -as (rédea → rédeas)
        // -o → -os (carro → carros)
        // -e → -es (ponte → pontes)
        variants.append(word + "s")

        // -r → -res (flor → flores, mar → mares)
        if word.hasSuffix("r") {
            variants.append(word + "es")
        }

        // -z → -zes (luz → luzes, paz → pazes)
        if word.hasSuffix("z") {
            variants.append(word + "es")
        }

        // -m → -ns (homem → homens, viagem → viagens)
        if word.hasSuffix("m") {
            let stem = String(word.dropLast())
            variants.append(stem + "ns")
        }

        // -l → -is (animal → animais, papel → papéis)
        if word.hasSuffix("l") {
            let stem = String(word.dropLast())
            variants.append(stem + "is")
            variants.append(stem + "éis") // papel → papéis
        }

        // -ão → -ões/-ães/-ãos (coração → corações, pão → pães, mão → mãos)
        if word.hasSuffix("ão") {
            let stem = String(word.dropLast(2))
            variants.append(stem + "ões")
            variants.append(stem + "ães")
            variants.append(stem + "ãos")
        }

        // -s words (unchanged in plural, but check singular → plural edge cases)
        // e.g., ônibus stays ônibus

        // Common verb conjugation patterns (infinitive → conjugated forms)
        // -ar verbs
        if word.hasSuffix("ar") {
            let stem = String(word.dropLast(2))
            variants.append(contentsOf: [
                stem + "o", stem + "a", stem + "as",
                stem + "amos", stem + "am",
                stem + "ei", stem + "ou", stem + "aram",
                stem + "ava", stem + "avam",
                stem + "ando"
            ])
        }

        // -er verbs
        if word.hasSuffix("er") {
            let stem = String(word.dropLast(2))
            variants.append(contentsOf: [
                stem + "o", stem + "e", stem + "es",
                stem + "emos", stem + "em",
                stem + "i", stem + "eu", stem + "eram",
                stem + "ia", stem + "iam",
                stem + "endo"
            ])
        }

        // -ir verbs
        if word.hasSuffix("ir") {
            let stem = String(word.dropLast(2))
            variants.append(contentsOf: [
                stem + "o", stem + "e", stem + "es",
                stem + "imos", stem + "em",
                stem + "i", stem + "iu", stem + "iram",
                stem + "ia", stem + "iam",
                stem + "indo"
            ])
        }

        return variants
    }

    /// The prompt text shown to the user (what they need to translate from)
    private var promptText: String {
        switch direction {
        case .ptToEn:
            return card.portuguese
        case .enToPt:
            // Use displayEnglish to strip parenthetical context from prompts
            return card.meanings.map(\.displayEnglish).joined(separator: " / ")
        }
    }

    /// All accepted answers joined for display when incorrect
    private var acceptedAnswers: String {
        switch direction {
        case .ptToEn:
            // Use displayEnglish to strip parenthetical context from displayed answers
            return card.meanings.map(\.displayEnglish).joined(separator: " / ")
        case .enToPt:
            return card.portuguese
        }
    }

    /// Unique English translations for EN→PT display
    private var uniqueEnglishTranslations: [String] {
        card.meanings.uniqueDisplayTranslations
    }

    var body: some View {
        VStack(spacing: 20) {
            // Header: CEFR level badge + speaker button (PT→EN only)
            VocabCardHeaderView(
                cefrLevel: card.cefrLevel,
                direction: direction,
                isSpeaking: isSpeaking,
                onSpeak: { onSpeak(card.portuguese) }
            )

            // Prompt word display
            VocabPromptView(
                direction: direction,
                promptText: promptText,
                hudState: hudState,
                userAnswer: userAnswer,
                acceptedAnswers: acceptedAnswers,
                exampleSentence: exampleSentence,
                isExampleRevealed: $isExampleRevealed,
                isSpeaking: isSpeaking,
                onSpeakExample: onSpeak
            )

            Spacer(minLength: 16)

            // Input area (only in typing state)
            if case .typing = hudState {
                VocabInputView(
                    inputText: $inputText,
                    isInputFocused: $isInputFocused,
                    onSubmit: {
                        submitAnswer()
                    }
                )
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            }

            // Action button
            VocabActionButton(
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
            if case .typing = hudState {
                isInputFocused = true
            }
        }
        .onChange(of: hudState) { _, newState in
            switch newState {
            case .typing:
                inputText = ""
                isExampleRevealed = false
                isInputFocused = true
            case .verified(let isCorrect):
                isInputFocused = false
                triggerHaptic(isCorrect: isCorrect)
            }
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

// MARK: - VocabCardHeaderView

struct VocabCardHeaderView: View {
    @Environment(\.theme) var theme

    let cefrLevel: CEFRLevel
    let direction: VocabReviewDirection
    let isSpeaking: Bool
    let onSpeak: () -> Void

    var body: some View {
        HStack {
            Text(cefrLevel.rawValue.uppercased())
                .font(.caption.weight(.semibold))
                .foregroundStyle(theme.primary)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .glassTag()

            Spacer()

            // Speaker button - only show for PT→EN direction (Portuguese on top)
            if direction == .ptToEn {
                SpeakButton(isSpeaking: isSpeaking) {
                    onSpeak()
                }
            }
        }
        .accessibilityIdentifier("vocabCardHeader")
    }
}

// MARK: - VocabPromptView

struct VocabPromptView: View {
    @Environment(\.theme) var theme

    let direction: VocabReviewDirection
    let promptText: String
    let hudState: VocabCardState
    let userAnswer: String
    let acceptedAnswers: String
    let exampleSentence: String?
    @Binding var isExampleRevealed: Bool
    let isSpeaking: Bool
    let onSpeakExample: (String) -> Void

    /// Accessibility identifier for the prompt word based on direction
    private var promptAccessibilityId: String {
        switch direction {
        case .ptToEn:
            return "vocabPortugueseWord"
        case .enToPt:
            return "vocabEnglishWord"
        }
    }

    var body: some View {
        VStack(spacing: 16) {
            // Prompt word (always visible)
            Text(promptText)
                .font(.largeTitle.weight(.bold))
                .foregroundStyle(theme.text)
                .multilineTextAlignment(.center)
                .accessibilityIdentifier(promptAccessibilityId)

            // Instruction or feedback
            Group {
                switch hudState {
                case .typing:
                    VStack(spacing: 12) {
                        // Touch-to-reveal example
                        if let example = exampleSentence {
                            if isExampleRevealed {
                                VocabExampleSentenceView(
                                    example: example,
                                    isSpeaking: isSpeaking,
                                    onSpeak: { onSpeakExample(example) }
                                )
                                .transition(.opacity.combined(with: .scale(scale: 0.95)))
                            } else {
                                VocabTouchToRevealHint()
                                    .onTapGesture {
                                        withAnimation(.easeInOut(duration: 0.2)) {
                                            isExampleRevealed = true
                                        }
                                    }
                            }
                        }
                    }
                    .accessibilityIdentifier("vocabPromptTyping")

                case .verified(let isCorrect):
                    if isCorrect {
                        correctFeedbackView
                    } else {
                        incorrectFeedbackView
                    }
                }
            }
        }
        .frame(minHeight: 100)
    }

    private var correctFeedbackView: some View {
        VStack(spacing: 8) {
            Text(userAnswer)
                .font(.title2.weight(.semibold))
                .foregroundStyle(theme.success)
                .accessibilityIdentifier("vocabAnswerCorrect")

            // Show example on correct answer too
            if let example = exampleSentence {
                VocabExampleSentenceView(
                    example: example,
                    isSpeaking: isSpeaking,
                    onSpeak: { onSpeakExample(example) }
                )
            }
        }
    }

    private var incorrectFeedbackView: some View {
        VStack(spacing: 8) {
            // User's incorrect answer with strikethrough
            Text(userAnswer)
                .font(.title2)
                .foregroundStyle(theme.error)
                .strikethrough()
                .accessibilityIdentifier("vocabAnswerIncorrect")

            // Correct answer(s)
            Text(acceptedAnswers)
                .font(.title2.weight(.semibold))
                .foregroundStyle(theme.success)
                .accessibilityIdentifier("vocabCorrectAnswer")

            // Show example on incorrect answer too
            if let example = exampleSentence {
                VocabExampleSentenceView(
                    example: example,
                    isSpeaking: isSpeaking,
                    onSpeak: { onSpeakExample(example) }
                )
            }
        }
    }
}

// MARK: - VocabTouchToRevealHint

struct VocabTouchToRevealHint: View {
    @Environment(\.theme) var theme

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "hand.tap")
                .font(.caption2)
            Text("Tap for example")
                .font(.caption2)
        }
        .foregroundStyle(theme.secondaryText.opacity(0.7))
        .accessibilityIdentifier("vocabTouchToRevealHint")
    }
}

// MARK: - VocabExampleSentenceView

struct VocabExampleSentenceView: View {
    @Environment(\.theme) var theme

    let example: String
    let isSpeaking: Bool
    let onSpeak: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Text(example)
                .font(.callout.italic())
                .foregroundStyle(theme.secondaryText)
                .multilineTextAlignment(.center)
                .lineLimit(nil)
                .minimumScaleFactor(0.7)
                .fixedSize(horizontal: false, vertical: true)

            Button {
                onSpeak()
            } label: {
                Image(systemName: isSpeaking ? "speaker.wave.3.fill" : "speaker.wave.2")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(theme.primary)
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isSpeaking ? "Stop speaking example" : "Speak example")
            .accessibilityIdentifier("speakExampleButton")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(theme.secondaryBackground.opacity(0.3))
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .accessibilityIdentifier("vocabExampleSentence")
    }
}

// MARK: - VocabInputView

struct VocabInputView: View {
    @Environment(\.theme) var theme

    @Binding var inputText: String
    var isInputFocused: FocusState<Bool>.Binding
    let onSubmit: () -> Void

    var body: some View {
        TextField("vocab.answer.placeholder", text: $inputText)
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
            .accessibilityIdentifier("vocabAnswerTextField")
    }
}

// MARK: - VocabActionButton

struct VocabActionButton: View {
    @Environment(\.theme) var theme

    let hudState: VocabCardState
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
        .accessibilityIdentifier(hudState == .typing ? "vocabSubmitButton" : "vocabContinueButton")
    }
}

// MARK: - Previews

// PT→EN Previews

#Preview("PT→EN Typing") {
    VStack {
        Spacer()

        VocabCardView(
            card: VocabCard(
                id: "quadra-001",
                baseWord: "quadra",
                gender: .feminine,
                cefrLevel: .a1,
                meanings: [
                    VocabMeaning(
                        english: "court",
                        cefrLevel: .a1,
                        context: "sports",
                        examples: ["Eles estão treinando na quadra de vôlei."]
                    ),
                    VocabMeaning(
                        english: "block",
                        cefrLevel: .a1,
                        context: "distance",
                        examples: ["O restaurante fica a duas quadras da escola."]
                    )
                ]
            ),
            direction: .ptToEn,
            hudState: .typing,
            userAnswer: "",
            isSpeaking: false,
            onSubmitAnswer: { _ in },
            onContinue: {},
            onSpeak: { _ in }
        )
    }
    .background {
        BackgroundView()
    }
    .ignoresSafeArea()
}

#Preview("PT→EN Correct") {
    VStack {
        Spacer()

        VocabCardView(
            card: VocabCard(
                id: "casa-001",
                baseWord: "casa",
                gender: .feminine,
                cefrLevel: .a1,
                meanings: [
                    VocabMeaning(english: "house", cefrLevel: .a1),
                    VocabMeaning(english: "home", cefrLevel: .a1)
                ]
            ),
            direction: .ptToEn,
            hudState: .verified(isCorrect: true),
            userAnswer: "house",
            isSpeaking: false,
            onSubmitAnswer: { _ in },
            onContinue: {},
            onSpeak: { _ in }
        )
    }
    .background {
        BackgroundView()
    }
    .ignoresSafeArea()
}

#Preview("PT→EN Incorrect") {
    VStack {
        Spacer()

        VocabCardView(
            card: VocabCard(
                id: "carro-001",
                baseWord: "carro",
                gender: .masculine,
                cefrLevel: .a1,
                meanings: [
                    VocabMeaning(english: "car", cefrLevel: .a1)
                ]
            ),
            direction: .ptToEn,
            hudState: .verified(isCorrect: false),
            userAnswer: "card",
            isSpeaking: false,
            onSubmitAnswer: { _ in },
            onContinue: {},
            onSpeak: { _ in }
        )
    }
    .background {
        BackgroundView()
    }
    .ignoresSafeArea()
}

// EN→PT Previews

#Preview("EN→PT Typing") {
    VStack {
        Spacer()

        VocabCardView(
            card: VocabCard(
                id: "casa-001",
                baseWord: "casa",
                gender: .feminine,
                cefrLevel: .a1,
                meanings: [
                    VocabMeaning(english: "house", cefrLevel: .a1),
                    VocabMeaning(english: "home", cefrLevel: .a1)
                ]
            ),
            direction: .enToPt,
            hudState: .typing,
            userAnswer: "",
            isSpeaking: false,
            onSubmitAnswer: { _ in },
            onContinue: {},
            onSpeak: { _ in }
        )
    }
    .background {
        BackgroundView()
    }
    .ignoresSafeArea()
}

#Preview("EN→PT Correct") {
    VStack {
        Spacer()

        VocabCardView(
            card: VocabCard(
                id: "casa-001",
                baseWord: "casa",
                gender: .feminine,
                cefrLevel: .a1,
                meanings: [
                    VocabMeaning(english: "house", cefrLevel: .a1),
                    VocabMeaning(english: "home", cefrLevel: .a1)
                ]
            ),
            direction: .enToPt,
            hudState: .verified(isCorrect: true),
            userAnswer: "a casa",
            isSpeaking: false,
            onSubmitAnswer: { _ in },
            onContinue: {},
            onSpeak: { _ in }
        )
    }
    .background {
        BackgroundView()
    }
    .ignoresSafeArea()
}

#Preview("EN→PT Incorrect") {
    VStack {
        Spacer()

        VocabCardView(
            card: VocabCard(
                id: "carro-001",
                baseWord: "carro",
                gender: .masculine,
                cefrLevel: .a1,
                meanings: [
                    VocabMeaning(english: "car", cefrLevel: .a1)
                ]
            ),
            direction: .enToPt,
            hudState: .verified(isCorrect: false),
            userAnswer: "a carro",
            isSpeaking: false,
            onSubmitAnswer: { _ in },
            onContinue: {},
            onSpeak: { _ in }
        )
    }
    .background {
        BackgroundView()
    }
    .ignoresSafeArea()
}
