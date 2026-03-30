import Foundation

public struct WeakVerb: Codable, Sendable, Equatable, Hashable {
    public let verbId: String
    public let easeFactor: Double

    public init(verbId: String, easeFactor: Double) {
        self.verbId = verbId
        self.easeFactor = easeFactor
    }
}

public struct CachedStats: Codable, Sendable {
    public var currentStreak: Int
    public var lastPracticeDate: Date?
    public var overallMastery: Double                  // Overall % mastered (interval >= 21) - deprecated, use per-type
    public var conjugationMastery: Double              // Conjugation % mastered (interval >= 21)
    public var vocabMastery: Double                    // Vocabulary % mastered (interval >= 21)
    public var tenseMastery: [String: Double]          // Tense.rawValue -> % mastered
    public var weakVerbIds: [String]                   // Top 10 by ease factor (deprecated, use weakVerbs)
    public var weakVerbs: [WeakVerb]                   // Top 10 by ease factor with data
    public var lastUpdated: Date

    public init(
        currentStreak: Int = 0,
        lastPracticeDate: Date? = nil,
        overallMastery: Double = 0.0,
        conjugationMastery: Double = 0.0,
        vocabMastery: Double = 0.0,
        tenseMastery: [String: Double] = [:],
        weakVerbIds: [String] = [],
        weakVerbs: [WeakVerb] = [],
        lastUpdated: Date = Date()
    ) {
        self.currentStreak = currentStreak
        self.lastPracticeDate = lastPracticeDate
        self.overallMastery = overallMastery
        self.conjugationMastery = conjugationMastery
        self.vocabMastery = vocabMastery
        self.tenseMastery = tenseMastery
        self.weakVerbIds = weakVerbIds
        self.weakVerbs = weakVerbs
        self.lastUpdated = lastUpdated
    }
}

public protocol StatsRepository: Sendable {
    func getStats() async throws -> CachedStats?
    func saveStats(_ stats: CachedStats) async throws
}
