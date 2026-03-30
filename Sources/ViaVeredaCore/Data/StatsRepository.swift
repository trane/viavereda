import Foundation

public struct CachedStats: Codable, Sendable {
    public var currentStreak: Int
    public var lastPracticeDate: Date?
    public var tenseMastery: [String: Double]          // Tense.rawValue -> % mastered
    public var weakVerbIds: [String]                   // Top 10 by ease factor
    public var lastUpdated: Date

    public init(
        currentStreak: Int = 0,
        lastPracticeDate: Date? = nil,
        tenseMastery: [String: Double] = [:],
        weakVerbIds: [String] = [],
        lastUpdated: Date = Date()
    ) {
        self.currentStreak = currentStreak
        self.lastPracticeDate = lastPracticeDate
        self.tenseMastery = tenseMastery
        self.weakVerbIds = weakVerbIds
        self.lastUpdated = lastUpdated
    }
}

public protocol StatsRepository: Sendable {
    func getStats() async throws -> CachedStats?
    func saveStats(_ stats: CachedStats) async throws
}
