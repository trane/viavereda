import Foundation
import SwiftData

@Model
public final class PracticeRecordEntity {
    @Attribute(.unique) public var id: String
    public var cardId: String
    public var cardTypeRaw: String
    public var easeFactor: Double
    public var interval: Int
    public var repetitions: Int
    public var nextDueDate: Date?
    public var lastPracticedDate: Date?
    public var isIrregularVerb: Bool
    public var lastReviewedPerson: String?
    public var lastReviewedSubjectVariant: String?

    public init(from record: PracticeRecord) {
        self.id = record.id
        self.cardId = record.cardId
        self.cardTypeRaw = record.cardType.rawValue
        self.easeFactor = record.easeFactor
        self.interval = record.interval
        self.repetitions = record.repetitions
        self.nextDueDate = record.nextDueDate
        self.lastPracticedDate = record.lastPracticedDate
        self.isIrregularVerb = record.isIrregularVerb
        self.lastReviewedPerson = record.lastReviewedPerson
        self.lastReviewedSubjectVariant = record.lastReviewedSubjectVariant
    }

    public func toPracticeRecord() -> PracticeRecord {
        var record = PracticeRecord(
            cardId: cardId,
            cardType: CardType(rawValue: cardTypeRaw) ?? .conjugation,
            isIrregular: isIrregularVerb
        )
        record.easeFactor = easeFactor
        record.interval = interval
        record.repetitions = repetitions
        record.nextDueDate = nextDueDate
        record.lastPracticedDate = lastPracticedDate
        record.lastReviewedPerson = lastReviewedPerson
        record.lastReviewedSubjectVariant = lastReviewedSubjectVariant
        return record
    }

    public func update(from record: PracticeRecord) {
        self.easeFactor = record.easeFactor
        self.interval = record.interval
        self.repetitions = record.repetitions
        self.nextDueDate = record.nextDueDate
        self.lastPracticedDate = record.lastPracticedDate
        self.lastReviewedPerson = record.lastReviewedPerson
        self.lastReviewedSubjectVariant = record.lastReviewedSubjectVariant
    }
}
