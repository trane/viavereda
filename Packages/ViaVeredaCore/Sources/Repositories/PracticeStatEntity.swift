import Foundation
import SwiftData

/// SwiftData entity for storing practice statistics at three granularity levels
@Model
public final class PracticeStatEntity {
    public var userId: String
    public var person: Person              // Direct enum support!
    public var tense: Tense?              // nil = person-only stat (Layer 3)
    public var ending: VerbEnding?        // nil = no ending scope (Layer 2)
    
    public var mistakes: Int
    public var totalAttempts: Int
    
    @Attribute(.unique) public var id: String  // Composite key: "userId:person:tense?:ending?"
    
    /// Error rate as a percentage (0.0 to 1.0)
    public var errorRate: Double {
        totalAttempts > 0 ? Double(mistakes) / Double(totalAttempts) : 0.0
    }
    
    public init(userId: String, person: Person, tense: Tense?, ending: VerbEnding?) {
        self.userId = userId
        self.person = person
        self.tense = tense
        self.ending = ending
        self.mistakes = 0
        self.totalAttempts = 0
        self.id = Self.makeKey(userId: userId, person: person, tense: tense, ending: ending)
    }
    
    /// Generate composite key for unique identification
    /// - Schema layers (examples):
    ///   - `person="eu", tense=nil, ending=nil` → Layer 3 (person-level): "userId:eu"
    ///   - `person="eu", tense="presente", ending=nil` → Layer 2 (person+tense): "userId:eu:presente"
    ///   - `person="eu", tense="presente", ending="ar"` → Layer 1 (person+tense+ending): "userId:eu:presente:ar"
    public static func makeKey(userId: String, person: Person, tense: Tense?, ending: VerbEnding?) -> String {
        var parts = [userId, person.rawValue]
        if let t = tense { parts.append(t.rawValue) }
        if let e = ending { parts.append(e.rawValue) }
        return parts.joined(separator: ":")
    }
}
