import SwiftUI

/// A speaker button that indicates whether speech is playing.
///
/// Usage:
/// ```swift
/// SpeakButton(isSpeaking: viewModel.isSpeaking) {
///     viewModel.speakCurrentWord()
/// }
/// ```
public struct SpeakButton: View {
    @Environment(\.theme) var theme

    let isSpeaking: Bool
    let action: () -> Void

    public init(isSpeaking: Bool, action: @escaping () -> Void) {
        self.isSpeaking = isSpeaking
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Image(systemName: isSpeaking ? "speaker.wave.3.fill" : "speaker.wave.2")
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(theme.primary)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isSpeaking ? "Stop speaking" : "Speak word")
        .accessibilityIdentifier("speakButton")
    }
}

// MARK: - Preview

#Preview("Speak Button - Idle") {
    SpeakButton(isSpeaking: false, action: {})
        .padding()
        .background(Color.gray.opacity(0.2))
}

#Preview("Speak Button - Speaking") {
    SpeakButton(isSpeaking: true, action: {})
        .padding()
        .background(Color.gray.opacity(0.2))
}
