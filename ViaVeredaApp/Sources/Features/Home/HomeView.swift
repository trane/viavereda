import SwiftUI
import ViaVeredaCore
import ViaVeredaUI

struct HomeView: View {
    @Environment(AppDependencies.self) private var dependencies
    @Environment(\.theme) var theme
    @State private var viewModel: HomeViewModel?
    @State private var router = NavigationRouter()
    @Namespace private var practiceTransition

    var body: some View {
        NavigationStack(path: $router.path) {
            VStack(spacing: 24) {
                Spacer()

                // Streak banner
                streakBanner

                // Practice cards
                if viewModel?.conjugationEnabled == true {
                    PracticeCardView(
                        title: "practice.card.conjugations",
                        dueCount: viewModel?.conjugationDueCount ?? 0,
                        mastery: viewModel?.conjugationMastery ?? 0.0,
                        color: theme.primary,
                        accessibilityID: "conjugation",
                        action: { startPractice(.conjugation) }
                    )
                    .matchedTransitionSource(id: "conjugation", in: practiceTransition)
                }

                if viewModel?.vocabularyEnabled == true {
                    PracticeCardView(
                        title: "practice.card.vocabulary",
                        dueCount: viewModel?.vocabularyDueCount ?? 0,
                        mastery: viewModel?.vocabularyMastery ?? 0.0,
                        color: theme.accent,
                        accessibilityID: "vocabulary",
                        action: { startPractice(.vocabulary) }
                    )
                    .matchedTransitionSource(id: "vocabulary", in: practiceTransition)
                }

                Spacer()
            }
            .padding()
            .background { BackgroundView() }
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
                        .navigationTransition(
                            .zoom(sourceID: router.lastSessionType?.rawValue ?? "conjugation",
                                  in: practiceTransition)
                        )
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

    // MARK: - Subviews

    private var streakBanner: some View {
        HStack(spacing: 4) {
            Text("\(viewModel?.currentStreak ?? 0)")
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .foregroundStyle(theme.primary)
            Text("streak.days")
                .font(.subheadline)
                .foregroundStyle(theme.secondaryText)
        }
        .accessibilityIdentifier("streakBanner")
    }

    // MARK: - Actions

    private func startPractice(_ type: SessionType) {
        Task {
            if let vm = viewModel {
                let cards = await vm.getSessionCards(for: type)
                router.navigateToPractice(cards: cards, type: type)
            }
        }
    }
}
