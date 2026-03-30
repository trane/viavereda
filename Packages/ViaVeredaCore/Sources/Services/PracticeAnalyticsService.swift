import Foundation
import SwiftData

/// Actor-isolated service for tracking practice analytics with owned ModelContext
public actor PracticeAnalyticsService {
    private let modelContext: ModelContext  // Background context, actor-isolated
    private var analytics: UserPracticeAnalytics  // In-memory snapshot for fast reads
    private let userId: String
    
    /// Initialize analytics service with a background context
    /// - Parameters:
    ///   - modelContext: Background ModelContext owned by this actor
    ///   - userId: User identifier for multi-user support
    public init(modelContext: ModelContext, userId: String = "default") {
        self.modelContext = modelContext
        self.userId = userId
        self.analytics = Self.loadAnalytics(from: modelContext, userId: userId)
    }
    
    /// Get current analytics snapshot (FAST - no DB query)
    /// - Returns: In-memory snapshot of user practice analytics
    public func getAnalytics() -> UserPracticeAnalytics {
        return analytics
    }
    
    /// Record a practice attempt (called by SessionCoordinator on FIRST attempt only)
    /// - Parameters:
    ///   - person: The person being practiced
    ///   - tense: The tense being practiced
    ///   - verbEnding: The verb ending type (ar/er/ir)
    ///   - isCorrect: Whether the attempt was correct
    public func recordAttempt(
        person: Person,
        tense: Tense,
        verbEnding: VerbEnding,
        isCorrect: Bool
    ) {
        // Update in-memory snapshot first (always current)
        updatePersonStats(person, isCorrect)
        updatePersonTenseStats(person, tense, isCorrect)
        updatePersonTenseEndingStats(person, tense, verbEnding, isCorrect)
        
        // Update SwiftData entities (3 rows)
        updateEntity(person: person, tense: nil, ending: nil, isCorrect: isCorrect)
        updateEntity(person: person, tense: tense, ending: nil, isCorrect: isCorrect)
        updateEntity(person: person, tense: tense, ending: verbEnding, isCorrect: isCorrect)
    }
    
    /// Persist changes to disk (batch save on app background/terminate)
    public func persist() throws {
        try modelContext.save()
    }
    
    // MARK: - Private Helpers: In-Memory Updates
    
    private func updatePersonStats(_ person: Person, _ isCorrect: Bool) {
        let key = person.rawValue
        var stat = analytics.personStats[key] ?? StatPair(mistakes: 0, totalAttempts: 0)
        stat.totalAttempts += 1
        if !isCorrect { stat.mistakes += 1 }
        analytics.personStats[key] = stat
    }
    
    private func updatePersonTenseStats(_ person: Person, _ tense: Tense, _ isCorrect: Bool) {
        let key = "\(person.rawValue):\(tense.rawValue)"
        var stat = analytics.personTenseStats[key] ?? StatPair(mistakes: 0, totalAttempts: 0)
        stat.totalAttempts += 1
        if !isCorrect { stat.mistakes += 1 }
        analytics.personTenseStats[key] = stat
    }
    
    private func updatePersonTenseEndingStats(
        _ person: Person, 
        _ tense: Tense, 
        _ verbEnding: VerbEnding, 
        _ isCorrect: Bool
    ) {
        let key = "\(person.rawValue):\(tense.rawValue):\(verbEnding.rawValue)"
        var stat = analytics.personTenseEndingStats[key] ?? StatPair(mistakes: 0, totalAttempts: 0)
        stat.totalAttempts += 1
        if !isCorrect { stat.mistakes += 1 }
        analytics.personTenseEndingStats[key] = stat
    }
    
    // MARK: - Private Helpers: SwiftData Updates
    
    private func updateEntity(person: Person, tense: Tense?, ending: VerbEnding?, isCorrect: Bool) {
        let key = PracticeStatEntity.makeKey(userId: userId, person: person, tense: tense, ending: ending)
        let predicate = #Predicate<PracticeStatEntity> { $0.id == key }
        
        if let entity = try? modelContext.fetch(FetchDescriptor(predicate: predicate)).first {
            entity.totalAttempts += 1
            if !isCorrect { entity.mistakes += 1 }
        } else {
            let newEntity = PracticeStatEntity(userId: userId, person: person, tense: tense, ending: ending)
            newEntity.totalAttempts = 1
            newEntity.mistakes = isCorrect ? 0 : 1
            modelContext.insert(newEntity)
        }
    }
    
    // MARK: - Private Helpers: Loading
    
    private static func loadAnalytics(from context: ModelContext, userId: String) -> UserPracticeAnalytics {
        let predicate = #Predicate<PracticeStatEntity> { $0.userId == userId }
        let entities = (try? context.fetch(FetchDescriptor(predicate: predicate))) ?? []
        
        var analytics = UserPracticeAnalytics(userId: userId)
        for entity in entities {
            let stat = StatPair(mistakes: entity.mistakes, totalAttempts: entity.totalAttempts)
            
            if entity.ending != nil {
                // Layer 1: person+tense+ending
                let key = "\(entity.person.rawValue):\(entity.tense!.rawValue):\(entity.ending!.rawValue)"
                analytics.personTenseEndingStats[key] = stat
            } else if entity.tense != nil {
                // Layer 2: person+tense
                let key = "\(entity.person.rawValue):\(entity.tense!.rawValue)"
                analytics.personTenseStats[key] = stat
            } else {
                // Layer 3: person only
                analytics.personStats[entity.person.rawValue] = stat
            }
        }
        return analytics
    }
}
