import Foundation

public protocol StatsCalculator: Sendable {
    func calculateStreak(currentStreak: Int, lastPracticeDate: Date?,
                        sessionCompletedDate: Date) -> Int
    func calculateTenseMastery(practiceRecords: [PracticeRecord],
                              cards: [ConjugationCard]) -> [Tense: Double]
    func calculateOverallMastery(practiceRecords: [PracticeRecord],
                                cards: [ConjugationCard]) -> Double
    func calculateConjugationMastery(practiceRecords: [PracticeRecord],
                                    cards: [ConjugationCard]) -> Double
    func calculateVocabMastery(practiceRecords: [PracticeRecord],
                              vocabCards: [VocabCard]) -> Double
    func findWeakVerbs(practiceRecords: [PracticeRecord],
                      cards: [ConjugationCard], limit: Int) -> [WeakVerb]
}

public struct DefaultStatsCalculator: StatsCalculator, Sendable {
    public init() {}

    public func calculateStreak(
        currentStreak: Int,
        lastPracticeDate: Date?,
        sessionCompletedDate: Date
    ) -> Int {
        guard let lastDate = lastPracticeDate else {
            // First practice ever
            return 1
        }

        let calendar = Calendar.current
        let lastDay = calendar.startOfDay(for: lastDate)
        let currentDay = calendar.startOfDay(for: sessionCompletedDate)

        let daysDifference = calendar.dateComponents([.day], from: lastDay, to: currentDay).day ?? 0

        if daysDifference == 0 {
            // Same day - maintain streak
            return currentStreak
        } else if daysDifference == 1 {
            // Next day - increment streak
            return currentStreak + 1
        } else {
            // Missed a day - reset streak
            return 1
        }
    }

    public func calculateTenseMastery(
        practiceRecords: [PracticeRecord],
        cards: [ConjugationCard]
    ) -> [Tense: Double] {
        // Group cards by tense
        var tenseCounts: [Tense: (mastered: Int, total: Int)] = [:]

        for card in cards {
            let tense = card.tense
            var counts = tenseCounts[tense] ?? (mastered: 0, total: 0)
            counts.total += 1

            // Check if mastered (interval >= 21 days)
            if let record = practiceRecords.first(where: { $0.cardId == card.id }),
               record.interval >= 21 {
                counts.mastered += 1
            }

            tenseCounts[tense] = counts
        }

        // Calculate percentages
        var tenseMastery: [Tense: Double] = [:]
        for (tense, counts) in tenseCounts {
            if counts.total > 0 {
                tenseMastery[tense] = Double(counts.mastered) / Double(counts.total) * 100.0
            } else {
                tenseMastery[tense] = 0.0
            }
        }

        return tenseMastery
    }

    public func calculateOverallMastery(
        practiceRecords: [PracticeRecord],
        cards: [ConjugationCard]
    ) -> Double {
        guard !cards.isEmpty else { return 0.0 }

        var masteredCount = 0
        for card in cards {
            // Check if mastered (interval >= 21 days)
            if let record = practiceRecords.first(where: { $0.cardId == card.id }),
               record.interval >= 21 {
                masteredCount += 1
            }
        }

        return Double(masteredCount) / Double(cards.count) * 100.0
    }

    public func calculateConjugationMastery(
        practiceRecords: [PracticeRecord],
        cards: [ConjugationCard]
    ) -> Double {
        // Conjugation mastery is the same as overall mastery for conjugation cards
        return calculateOverallMastery(practiceRecords: practiceRecords, cards: cards)
    }

    public func calculateVocabMastery(
        practiceRecords: [PracticeRecord],
        vocabCards: [VocabCard]
    ) -> Double {
        guard !vocabCards.isEmpty else { return 0.0 }

        // Filter to only vocabulary practice records
        let vocabRecords = practiceRecords.filter { $0.cardType == .vocabulary }

        var masteredCount = 0
        for card in vocabCards {
            // Check if mastered (interval >= 21 days) - same threshold as conjugation
            if let record = vocabRecords.first(where: { $0.cardId == card.id }),
               record.interval >= 21 {
                masteredCount += 1
            }
        }

        return Double(masteredCount) / Double(vocabCards.count) * 100.0
    }

    public func findWeakVerbs(
        practiceRecords: [PracticeRecord],
        cards: [ConjugationCard],
        limit: Int
    ) -> [WeakVerb] {
        // Aggregate ease factors by verb ID
        var verbEaseFactors: [String: (sum: Double, count: Int)] = [:]

        for card in cards {
            if let record = practiceRecords.first(where: { $0.cardId == card.id }) {
                var factors = verbEaseFactors[card.verbId] ?? (sum: 0.0, count: 0)
                factors.sum += record.easeFactor
                factors.count += 1
                verbEaseFactors[card.verbId] = factors
            }
        }

        // Calculate average ease factor per verb
        let verbAverages = verbEaseFactors.map { (verbId, factors) -> WeakVerb in
            let average = factors.sum / Double(factors.count)
            return WeakVerb(verbId: verbId, easeFactor: average)
        }

        // Sort by ease factor (lowest first) and take top N
        let weakVerbs = verbAverages
            .sorted { $0.easeFactor < $1.easeFactor }
            .prefix(limit)

        return Array(weakVerbs)
    }
}
