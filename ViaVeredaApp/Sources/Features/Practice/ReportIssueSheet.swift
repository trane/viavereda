import SwiftUI
import ViaVeredaCore
import ViaVeredaUI

/// A sheet that allows users to report issues with a card's content.
///
/// Provides an optional comment field for users to describe the issue.
struct ReportIssueSheet: View {
    @Environment(\.theme) var theme
    @State private var comment: String = ""
    let cardId: String
    let cardType: CardType
    let onSubmit: (CardIssueReport) -> Void
    let onCancel: () -> Void

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                // Header explanation
                VStack(spacing: 8) {
                    Image(systemName: "flag.fill")
                        .font(.system(size: 40))
                        .foregroundStyle(theme.warning)
                        .accessibilityIdentifier("reportIssueIcon")

                    Text("report.issue.title")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(theme.text)

                    Text("report.issue.description")
                        .font(.body)
                        .foregroundStyle(theme.secondaryText)
                        .multilineTextAlignment(.center)
                }
                .padding(.top, 8)

                // Optional comment field
                VStack(alignment: .leading, spacing: 8) {
                    Text("report.issue.comment.label")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(theme.text)

                    TextField("report.issue.comment.placeholder", text: $comment, axis: .vertical)
                        .textFieldStyle(.roundedBorder)
                        .lineLimit(3...6)
                        .accessibilityIdentifier("reportIssueComment")
                }
                .padding(.horizontal)

                Spacer()

                // Submit button
                Button {
                    let report = CardIssueReport(
                        cardId: cardId,
                        cardType: cardType,
                        comment: comment.isEmpty ? nil : comment
                    )
                    onSubmit(report)
                } label: {
                    Text("report.issue.submit")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(theme.primary)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .accessibilityIdentifier("submitReportButton")
                .padding(.horizontal)
            }
            .padding()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("cancel") {
                        onCancel()
                    }
                    .accessibilityIdentifier("cancelReportButton")
                }
            }
        }
        .presentationDetents([.medium])
    }
}

#Preview {
    ReportIssueSheet(
        cardId: "test-card-1",
        cardType: .conjugation,
        onSubmit: { _ in },
        onCancel: {}
    )
}
