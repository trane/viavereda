import Foundation

/// A pair of statistics tracking mistakes and total attempts
public struct StatPair: Codable, Sendable {
    public var mistakes: Int
    public var totalAttempts: Int
    
    /// Error rate as a percentage (0.0 to 1.0)
    public var errorRate: Double {
        totalAttempts > 0 ? Double(mistakes) / Double(totalAttempts) : 0.0
    }
    
    public init(mistakes: Int = 0, totalAttempts: Int = 0) {
        self.mistakes = mistakes
        self.totalAttempts = totalAttempts
    }
}

/// In-memory snapshot of user practice analytics loaded from PracticeStatEntity
public struct UserPracticeAnalytics: Codable, Sendable {
    public var userId: String
    
    // Three levels of granularity - in-memory snapshot loaded from PracticeStatEntity
    
    /// Layer 3: Person-level stats (e.g., "eu" -> mistakes/attempts)
    public var personStats: [String: StatPair]
    
    /// Layer 2: Person + Tense stats (e.g., "eu:presente" -> mistakes/attempts)
    public var personTenseStats: [String: StatPair]
    
    /// Layer 1: Person + Tense + Ending stats (e.g., "eu:presente:ar" -> mistakes/attempts)
    public var personTenseEndingStats: [String: StatPair]
    
    public init(userId: String = "default") {
        self.userId = userId
        self.personStats = [:]
        self.personTenseStats = [:]
        self.personTenseEndingStats = [:]
    }
}
