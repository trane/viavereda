import Foundation

/// Represents the ending type of a Portuguese verb infinitive
public enum VerbEnding: String, Codable, Sendable {
    case ar
    case er
    case ir
    
    /// Extract the verb ending from an infinitive
    /// - Parameter infinitive: The verb infinitive (e.g., "falar", "comer", "partir")
    /// - Returns: The corresponding VerbEnding, defaulting to .ar if unrecognized
    public static func from(infinitive: String) -> VerbEnding {
        if infinitive.hasSuffix("ar") { return .ar }
        if infinitive.hasSuffix("er") { return .er }
        if infinitive.hasSuffix("ir") { return .ir }
        return .ar // Default to most common
    }
}
