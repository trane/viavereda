import SwiftUI
import ViaVeredaCore
import ViaVeredaUI

struct TenseExplanationView: View {
    @Environment(\.theme) var theme
    let tense: Tense

    private var explanation: TenseExplanation {
        TenseExplanation.forTense(tense)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                // Tense Name and Hint
                VStack(alignment: .leading, spacing: 8) {
                    Text(tense.displayName)
                        .font(.title.weight(.bold))
                        .foregroundStyle(theme.text)
                        .accessibilityIdentifier("tenseDisplayName")

                    Text(LocalizedStringKey(tense.hintKey))
                        .font(.body)
                        .foregroundStyle(theme.secondaryText)
                        .accessibilityIdentifier("tenseHint")
                }

                // Common Mistakes Section
                if !explanation.commonMistakeKeys.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("tense.explanation.common.mistakes.title")
                            .font(.headline)
                            .foregroundStyle(theme.text)
                            .accessibilityIdentifier("commonMistakesTitle")

                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(Array(explanation.commonMistakeKeys.enumerated()), id: \.offset) { index, mistakeKey in
                                HStack(alignment: .top, spacing: 8) {
                                    Text("•")
                                        .foregroundStyle(theme.secondaryText)
                                    Text(LocalizedStringKey(mistakeKey))
                                        .font(.body)
                                        .foregroundStyle(theme.text)
                                        .accessibilityIdentifier("commonMistake-\(index)")
                                }
                            }
                        }
                    }
                    .padding()
                    .background(Color(.systemGray6))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }

                // Example Sentences Section
                if !explanation.exampleSentences.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("tense.explanation.examples.title")
                            .font(.headline)
                            .foregroundStyle(theme.text)
                            .accessibilityIdentifier("examplesTitle")

                        VStack(alignment: .leading, spacing: 12) {
                            ForEach(Array(explanation.exampleSentences.enumerated()), id: \.offset) { index, sentence in
                                Text(sentence)
                                    .font(.body)
                                    .foregroundStyle(theme.text)
                                    .italic()
                                    .accessibilityIdentifier("exampleSentence-\(index)")
                            }
                        }
                    }
                    .padding()
                    .background(theme.primary.opacity(0.1))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }
            .padding()
        }
        .navigationTitle("tense.explanation.title")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack {
        TenseExplanationView(tense: .presente)
    }
}

#Preview("Pretérito Perfeito") {
    NavigationStack {
        TenseExplanationView(tense: .preteritoPerfeito)
    }
}

#Preview("Subjuntivo") {
    NavigationStack {
        TenseExplanationView(tense: .presenteDoSubjuntivo)
    }
}
