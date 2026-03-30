import SwiftUI
import ViaVeredaCore

struct HomeView: View {
    @Environment(AppDependencies.self) private var dependencies
    @Environment(\.theme) var theme
    @State private var viewModel: HomeViewModel?
    @State private var showingSettings = false
    @State private var sessionCards: [ConjugationCard] = []
    @State private var isShowingPractice = false

    // User preferences (would come from UserDefaults/Settings)
    @State private var selectedLevels: Set<CEFRLevel> = [.a1]
    @State private var selectedTenses: Set<String> = ["presente"]

    var body: some View {
        NavigationStack {
            VStack(spacing: 32) {
                Spacer()

                statsCard

                Button {
                    Task {
                        if let vm = viewModel {
                            sessionCards = await vm.getSessionCards()
                            isShowingPractice = true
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
            .navigationTitle("Via Vereda")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityIdentifier("settingsButton")
                }
            }
            .sheet(isPresented: $showingSettings) {
                SettingsView()
            }
            .onChange(of: showingSettings) { oldValue, newValue in
                if oldValue == true && newValue == false {
                    Task {
                        await viewModel?.loadData()
                    }
                }
            }
            .navigationDestination(isPresented: $isShowingPractice) {
                PracticeSessionView(cards: sessionCards)
            }
        }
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
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 16))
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
}

#Preview {
    HomeView()
        .environment(try! AppDependencies())
}
