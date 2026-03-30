import Foundation

public struct PracticeRecord: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let cardId: String
    public let cardType: CardType
    public var easeFactor: Double
    public var interval: Int
    public var repetitions: Int
    public var nextDueDate: Date?
    public var lastPracticedDate: Date?
    public let isIrregularVerb: Bool
    public var lastReviewedPerson: String?
    public var lastReviewedSubjectVariant: String?

    public var isDue: Bool {
        guard let dueDate = nextDueDate else { return true }
        return dueDate <= Date()
    }

    public init(cardId: String, cardType: CardType, isIrregular: Bool = false) {
        self.id = "\(cardType.rawValue)-\(cardId)"
        self.cardId = cardId
        self.cardType = cardType
        self.easeFactor = isIrregular ? 1.8 : 2.5  // Irregular verb weighting
        self.interval = 0
        self.repetitions = 0
        self.nextDueDate = nil
        self.lastPracticedDate = nil
        self.isIrregularVerb = isIrregular
        self.lastReviewedPerson = nil
        self.lastReviewedSubjectVariant = nil
    }
}
