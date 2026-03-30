import Foundation
import SwiftData

@Model
public final class CachedStatsEntity {
    @Attribute(.unique) public var id: String
    public var currentStreak: Int
    public var lastPracticeDate: Date?
    public var tenseMastery: [String: Double]
    public var weakVerbIds: [String]
    public var lastUpdated: Date

    public init(from stats: CachedStats) {
        self.id = "singleton"
        self.currentStreak = stats.currentStreak
        self.lastPracticeDate = stats.lastPracticeDate
        self.tenseMastery = stats.tenseMastery
        self.weakVerbIds = stats.weakVerbIds
        self.lastUpdated = stats.lastUpdated
    }

    public func toCachedStats() -> CachedStats {
        CachedStats(
            currentStreak: currentStreak,
            lastPracticeDate: lastPracticeDate,
            tenseMastery: tenseMastery,
            weakVerbIds: weakVerbIds,
            lastUpdated: lastUpdated
        )
    }

    public func update(from stats: CachedStats) {
        self.currentStreak = stats.currentStreak
        self.lastPracticeDate = stats.lastPracticeDate
        self.tenseMastery = stats.tenseMastery
        self.weakVerbIds = stats.weakVerbIds
        self.lastUpdated = stats.lastUpdated
    }
}
