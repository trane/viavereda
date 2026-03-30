public enum Person: String, Codable, CaseIterable, Sendable {
    case eu
    case voce_ele_ela
    case nos
    case voces_eles_elas

    public var subjectVariants: [String] {
        switch self {
        case .eu: return ["eu"]
        case .voce_ele_ela: return ["você", "ele", "ela", "a gente"]
        case .nos: return ["nós"]
        case .voces_eles_elas: return ["vocês", "eles", "elas"]
        }
    }

    // Reflexive pronouns for reflexive verbs (e.g., chamar-se)
    public var reflexivePronoun: String {
        switch self {
        case .eu: return "me"
        case .voce_ele_ela: return "se"
        case .nos: return "nos"
        case .voces_eles_elas: return "se"
        }
    }
}
