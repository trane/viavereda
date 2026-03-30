import SwiftUI
import ViaVeredaCore
import ViaVeredaUI

struct CEFRLevelPickerView: View {
    let title: LocalizedStringKey
    @Binding var selectedLevel: CEFRLevel
    @Environment(\.theme) var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(theme.secondary)

            HStack(spacing: 8) {
                ForEach(CEFRLevel.allCases, id: \.self) { level in
                    Button {
                        selectedLevel = level
                    } label: {
                        Text(level.displayName)
                            .font(.subheadline.weight(.medium))
                            .frame(minWidth: 36)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(
                                level == selectedLevel
                                    ? theme.accent
                                    : theme.secondaryBackground
                            )
                            .foregroundStyle(
                                level == selectedLevel
                                    ? .white
                                    : theme.text
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("cefrLevel\(level.displayName)")
                }
            }

            Text(levelDescription)
                .font(.caption)
                .foregroundStyle(theme.secondary)
        }
    }

    private var levelDescription: String {
        switch selectedLevel {
        case .a1:
            return "Basic vocabulary (~500 words)"
        case .a2:
            return "Elementary vocabulary (~1,000 words)"
        case .b1:
            return "Intermediate vocabulary (~2,400 words)"
        case .b2:
            return "Upper intermediate vocabulary (~4,000 words)"
        case .c1:
            return "Advanced vocabulary (~8,000 words)"
        case .c2:
            return "Mastery vocabulary (10,000+ words)"
        }
    }
}

#Preview {
    CEFRLevelPickerView(
        title: "Vocabulary Level",
        selectedLevel: .constant(.b1)
    )
    .padding()
}
