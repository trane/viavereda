import SwiftUI
import ViaVeredaCore
import ViaVeredaUI

/// Shows context breakdown after answer reveal in EN→PT practice.
///
/// Displays each meaning with its context tag to help users learn
/// the different usages of the Portuguese word.
struct EnToPtContextBreakdownView: View {
    @Environment(\.theme) var theme

    let meanings: [VocabMeaning]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(meanings.enumerated()), id: \.offset) { index, meaning in
                HStack {
                    Text(meaning.context ?? "general")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(theme.primary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .glassTag()

                    Text(meaning.displayEnglish)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(theme.text)

                    Spacer()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .accessibilityIdentifier("enToPtContextRow-\(index)")

                if index < meanings.count - 1 {
                    Divider()
                        .background(theme.secondaryText.opacity(0.2))
                }
            }
        }
        .background(theme.secondaryBackground.opacity(0.3))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .accessibilityIdentifier("enToPtContextBreakdown")
    }
}

#Preview {
    EnToPtContextBreakdownView(meanings: [
        VocabMeaning(english: "tongue", cefrLevel: .a2, context: "anatomy"),
        VocabMeaning(english: "language", cefrLevel: .a2, context: "linguistics"),
        VocabMeaning(english: "tongue", cefrLevel: .b1, context: "geography")
    ])
    .padding()
    .background { BackgroundView() }
}
