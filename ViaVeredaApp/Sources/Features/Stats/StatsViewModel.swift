import SwiftUI
import ViaVeredaCore

@Observable
@MainActor
public final class StatsViewModel {
    private let statsRepository: StatsRepository
    private let reviewHistoryRepository: ReviewHistoryRepository

    private(set) var currentStreak: Int = 0
    private(set) var conjugationMastery: Double = 0.0
    private(set) var vocabMastery: Double = 0.0
    private(set) var tenseMastery: [Tense: Double] = [:]
    private(set) var weakVerbs: [WeakVerb] = []
    private(set) var calendarData: [CalendarDay] = []
    private(set) var totalCardsCompleted: Int = 0
    private(set) var averageCardsPerDay: Double = 0.0

    public init(statsRepository: StatsRepository, reviewHistoryRepository: ReviewHistoryRepository) {
        self.statsRepository = statsRepository
        self.reviewHistoryRepository = reviewHistoryRepository
    }

    func loadStats() async {
        do {
            guard let stats = try await statsRepository.getStats() else {
                return
            }

            self.currentStreak = stats.currentStreak
            self.conjugationMastery = stats.conjugationMastery
            self.vocabMastery = stats.vocabMastery
            self.weakVerbs = stats.weakVerbs

            // Convert string keys back to Tense enum
            self.tenseMastery = Dictionary(uniqueKeysWithValues: stats.tenseMastery.compactMap { (key, value) in
                guard let tense = Tense(rawValue: key) else { return nil }
                return (tense, value)
            })

            // Load calendar heat map data
            await loadCalendarData()
        } catch {
            print("Error loading stats: \(error)")
        }
    }

    private func loadCalendarData() async {
        do {
            let calendar = Calendar.current
            let today = calendar.startOfDay(for: Date())

            // Get last 90 days of data
            guard let startDate = calendar.date(byAdding: .day, value: -89, to: today) else {
                return
            }

            let entries = try await reviewHistoryRepository.fetchForDateRange(start: startDate, end: today)

            // Group entries by day
            var dailyCounts: [Date: Int] = [:]
            for entry in entries {
                let dayStart = calendar.startOfDay(for: entry.timestamp)
                dailyCounts[dayStart, default: 0] += 1
            }

            // Calculate total and average
            self.totalCardsCompleted = entries.count
            let daysWithPractice = dailyCounts.count
            self.averageCardsPerDay = daysWithPractice > 0 ? Double(entries.count) / Double(daysWithPractice) : 0.0

            // Create calendar data for all 90 days
            var calendarDays: [CalendarDay] = []
            for dayOffset in 0..<90 {
                if let date = calendar.date(byAdding: .day, value: -89 + dayOffset, to: today) {
                    let count = dailyCounts[date] ?? 0
                    calendarDays.append(CalendarDay(date: date, count: count))
                }
            }

            self.calendarData = calendarDays
        } catch {
            print("Error loading calendar data: \(error)")
        }
    }
}

public struct CalendarDay: Identifiable, Equatable {
    public let id = UUID()
    public let date: Date
    public let count: Int

    public var intensity: Double {
        // Map count to 0.0-1.0 intensity (max at 20+ cards)
        return min(Double(count) / 20.0, 1.0)
    }
}
