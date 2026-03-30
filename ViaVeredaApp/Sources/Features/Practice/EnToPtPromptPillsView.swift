import SwiftUI
import ViaVeredaCore
import ViaVeredaUI

/// Displays deduplicated English translations as horizontal glass pills for EN→PT prompts.
///
/// Shows all pills if ≤3 unique translations, otherwise shows first 2 + "N more..." expansion.
struct EnToPtPromptPillsView: View {
    @Environment(\.theme) var theme

    let translations: [String]

    /// Maximum pills to show before truncation
    private let maxVisible = 3

    @State private var isExpanded = false

    private var visibleTranslations: [String] {
        if translations.count <= maxVisible || isExpanded {
            return translations
        }
        return Array(translations.prefix(2))
    }

    private var hiddenCount: Int {
        translations.count > maxVisible && !isExpanded
            ? translations.count - 2
            : 0
    }

    var body: some View {
        FlowLayout(spacing: 8) {
            ForEach(visibleTranslations, id: \.self) { translation in
                Text(translation)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(theme.text)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .glassTag()
                    .accessibilityIdentifier("enToPtPill-\(translation)")
            }

            if hiddenCount > 0 {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        isExpanded = true
                    }
                } label: {
                    Text("+\(hiddenCount) more")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(theme.primary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .glassTag()
                }
                .accessibilityIdentifier("enToPtExpandButton")
            }
        }
        .accessibilityIdentifier("enToPtPromptPills")
    }
}

#Preview("2 Meanings") {
    EnToPtPromptPillsView(translations: ["tongue", "language"])
        .padding()
        .background { BackgroundView() }
}

#Preview("4 Meanings - Truncated") {
    EnToPtPromptPillsView(translations: ["tongue", "language", "dialect", "speech"])
        .padding()
        .background { BackgroundView() }
}
