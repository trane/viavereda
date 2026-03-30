import SwiftUI
import ViaVeredaCore

@Observable
@MainActor
public final class StatsViewModel {
    private let statsRepository: StatsRepository

    private(set) var currentStreak: Int = 0
    private(set) var tenseMastery: [Tense: Double] = [:]
    private(set) var weakVerbs: [String] = []

    public init(statsRepository: StatsRepository) {
        self.statsRepository = statsRepository
    }

    func loadStats() async {
        do {
            guard let stats = try await statsRepository.getStats() else {
                return
            }

            self.currentStreak = stats.currentStreak
            self.weakVerbs = stats.weakVerbIds

            // Convert string keys back to Tense enum
            self.tenseMastery = Dictionary(uniqueKeysWithValues: stats.tenseMastery.compactMap { (key, value) in
                guard let tense = Tense(rawValue: key) else { return nil }
                return (tense, value)
            })
        } catch {
            print("Error loading stats: \(error)")
        }
    }
}
