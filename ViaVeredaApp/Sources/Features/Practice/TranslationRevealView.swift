import SwiftUI
import ViaVeredaCore
import ViaVeredaUI

/// Two-state translation disclosure: hidden -> revealed (stays revealed)
/// State 0: Shows "Tap to see translation" prompt (muted)
/// State 1+: Shows natural translation (stays revealed, no cycling back)
struct TranslationRevealView: View {
    @Environment(\.theme) var theme
    @Binding var revealState: Int
    let translationNatural: String?

    var body: some View {
        Button {
            advanceState()
        } label: {
            content
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("translationRevealButton")
    }

    @ViewBuilder
    private var content: some View {
        switch revealState {
        case 0:
            // Hidden state - show prompt
            Text("translation.tap.to.reveal")
                .font(.subheadline)
                .foregroundStyle(theme.secondaryText.opacity(0.6))
                .accessibilityIdentifier("translationHiddenPrompt")
        default:
            // State 1+: Show translation (stays revealed)
            if let natural = translationNatural {
                Text(natural)
                    .font(.subheadline)
                    .foregroundStyle(theme.secondaryText)
                    .multilineTextAlignment(.center)
                    .lineLimit(nil)
                    .accessibilityIdentifier("translationNatural")
            } else {
                EmptyView()
            }
        }
    }

    private func advanceState() {
        if revealState == 0 {
            revealState = 1
        }
        // State 1+: stay revealed, don't cycle back
    }
}

#Preview("Hidden State") {
    TranslationRevealView(
        revealState: .constant(0),
        translationNatural: "I speak Portuguese with my kids."
    )
    .padding()
}

#Preview("Revealed State") {
    TranslationRevealView(
        revealState: .constant(1),
        translationNatural: "I speak Portuguese with my kids."
    )
    .padding()
}

#Preview("No Translation") {
    TranslationRevealView(
        revealState: .constant(0),
        translationNatural: nil
    )
    .padding()
}
