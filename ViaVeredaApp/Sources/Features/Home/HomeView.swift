import SwiftUI
import ViaVeredaCore
import ViaVeredaUI

struct HomeView: View {
    @Environment(AppDependencies.self) private var dependencies
    @Environment(\.theme) var theme
    @State private var viewModel: HomeViewModel?
    @State private var router = NavigationRouter()

    // User preferences (would come from UserDefaults/Settings)
    @State private var selectedLevels: Set<CEFRLevel> = [.a1]
    @State private var selectedTenses: Set<String> = ["presente"]

    var body: some View {
        NavigationStack(path: $router.path) {
            ZStack {
                BackgroundView()

                VStack(spacing: 32) {
                    Spacer()

                    statsCard

                    sessionTypeIndicator

                    Button {
                        Task {
                            if let vm = viewModel {
                                let cards = await vm.getSessionCards()
                                router.navigateToPractice(cards: cards)
                            }
                        }
                    } label: {
                        practiceButton
                    }
                    .disabled(viewModel == nil)
                    .accessibilityIdentifier("startPracticeButton")

                    Spacer()
                }
                .padding()
            }
            .navigationTitle("Via Vereda")
            .navigationBarTitleDisplayMode(.large)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        router.showSettings()
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityIdentifier("settingsButton")
                }
            }
            .sheet(isPresented: $router.showingSettings) {
                SettingsView()
            }
            .onChange(of: router.showingSettings) { oldValue, newValue in
                if oldValue == true && newValue == false {
                    Task {
                        await viewModel?.loadData()
                    }
                }
            }
            .navigationDestination(for: AppDestination.self) { destination in
                switch destination {
                case .practiceSession:
                    PracticeSessionView(cards: router.sessionCards)
                case .settings:
                    SettingsView()
                }
            }
        }
        .background(Color.clear)
        .environment(router)
        .task {
            if viewModel == nil {
                viewModel = dependencies.makeHomeViewModel()
            }
            await viewModel?.loadData()
        }
    }

    private var statsCard: some View {
        VStack(spacing: 16) {
            HStack(spacing: 32) {
                statItem(value: "\(viewModel?.dueCardCount ?? 0)", label: "cards.due")
                statItem(value: "\(viewModel?.currentStreak ?? 0)", label: "streak.days")
                statItem(value: String(format: "%.0f%%", viewModel?.mastery ?? 0.0), label: "mastery.percentage")
            }
        }
        .padding()
        .glassCard()
    }

    private func statItem(value: String, label: LocalizedStringKey) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 36, weight: .bold, design: .rounded))
                .foregroundStyle(theme.primary)
                .accessibilityIdentifier("\(label)")
            Text(label)
                .font(.subheadline)
                .foregroundStyle(theme.secondaryText)
        }
    }

    private var practiceButton: some View {
        Text("practice.button.start")
            .font(.title2.weight(.semibold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(theme.primary)
            .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    @ViewBuilder
    private var sessionTypeIndicator: some View {
        VStack(spacing: 12) {
            // Show the due count for the effective session type
            Text(sessionTypeDescription)
                .font(.headline)
                .foregroundStyle(theme.text)
                .accessibilityIdentifier("sessionTypeIndicator")

            // Show switch button only when both types have due cards
            if viewModel?.canSwitchSessionType == true {
                Button {
                    viewModel?.switchSessionType()
                } label: {
                    Text(viewModel?.alternativeSessionTypeLabel ?? "")
                        .font(.subheadline)
                        .foregroundStyle(theme.accent)
                }
                .accessibilityIdentifier("sessionTypeSwitchButton")
            }
        }
    }

    private var sessionTypeDescription: String {
        guard let vm = viewModel else { return "" }
        let count = vm.effectiveDueCount
        switch vm.effectiveSessionType {
        case .conjugation:
            return "\(count) conjugation card\(count == 1 ? "" : "s") due"
        case .vocabulary:
            return "\(count) vocabulary card\(count == 1 ? "" : "s") due"
        }
    }
}

#Preview {
    HomeView()
        .environment(try! AppDependencies())
}
