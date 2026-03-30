import SwiftUI
import ViaVeredaUI

struct PracticeCardView: View {
    let title: LocalizedStringKey
    let dueCount: Int
    let mastery: Double  // 0.0 to 100.0 (percentage)
    let color: Color
    let accessibilityID: String  // "conjugation" or "vocabulary"
    let action: () -> Void

    @Environment(\.theme) var theme

    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                // Left: mastery percentage in large bold text
                Text(String(format: "%.0f%%", mastery))
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .foregroundStyle(color)
                    .frame(width: 80)

                // Middle: title + due count
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(theme.text)

                    Text(dueCountText)
                        .font(.subheadline)
                        .foregroundStyle(theme.secondaryText)
                }

                Spacer()

                // Right: chevron affordance
                Image(systemName: "chevron.right")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(theme.secondaryText)
            }
            .padding()
            .frame(maxWidth: .infinity)
            .frame(minHeight: 80)
        }
        .buttonStyle(.plain)
        .glassCard()
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityDescription)
        .accessibilityHint(Text("practice.card.hint"))
        .accessibilityIdentifier("practiceCard.\(accessibilityID)")
    }

    private var dueCountText: String {
        if dueCount == 1 {
            return String(localized: "practice.card.due_one")
        } else if dueCount > 1 {
            return String(localized: "practice.card.due_other \(dueCount)")
        } else {
            return String(localized: "practice.card.caught_up")
        }
    }

    private var accessibilityDescription: String {
        "\(accessibilityID): \(dueCount) cards due, \(String(format: "%.0f", mastery))% mastered"
    }
}
