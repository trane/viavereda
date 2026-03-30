import Foundation

public enum VocabCardLoaderError: Error {
    case invalidJSON
    case fileNotFound(String)
}

// MARK: - Vocab Data V1 Models

private struct VocabDataV1: Codable {
    let version: String
    let metadata: Metadata
    let cards: [VocabCardDTO]

    struct Metadata: Codable {
        let generated: String
        let cardCount: Int
        let uniqueWords: Int
    }

    struct VocabCardDTO: Codable {
        let id: String
        let baseWord: String
        let gender: String
        let cefrLevel: String
        let meanings: [VocabMeaningDTO]
    }

    struct VocabMeaningDTO: Codable {
        let english: String
        let cefrLevel: String
        let context: String?
        let examples: [String]?
    }
}

public enum VocabCardLoader {

    public static func loadVocabCards(from data: Data) throws -> [VocabCard] {
        do {
            let decoder = JSONDecoder()
            let vocabData = try decoder.decode(VocabDataV1.self, from: data)
            return try vocabData.cards.compactMap { dto -> VocabCard? in
                try mapToVocabCard(dto)
            }
        } catch {
            throw VocabCardLoaderError.invalidJSON
        }
    }

    public static func loadVocabCards(fromBundle bundle: Bundle, fileName: String) throws -> [VocabCard] {
        guard let url = bundle.url(forResource: fileName, withExtension: "json") else {
            throw VocabCardLoaderError.fileNotFound(fileName)
        }
        let data = try Data(contentsOf: url)
        return try loadVocabCards(from: data)
    }

    public static func loadVocabCards(fromBundle bundle: Bundle) async throws -> [VocabCard] {
        try loadVocabCards(fromBundle: bundle, fileName: "vocab-data")
    }

    private static func mapToVocabCard(_ dto: VocabDataV1.VocabCardDTO) throws -> VocabCard? {
        // Parse gender
        guard let gender = Gender(rawValue: dto.gender) else {
            return nil
        }

        // Parse CEFR level (convert to lowercase to match enum)
        guard let cefrLevel = CEFRLevel(rawValue: dto.cefrLevel.lowercased()) else {
            return nil
        }

        // Parse meanings
        let meanings = dto.meanings.compactMap { meaningDTO -> VocabMeaning? in
            guard let meaningCefrLevel = CEFRLevel(rawValue: meaningDTO.cefrLevel.lowercased()) else {
                return nil
            }
            return VocabMeaning(
                english: meaningDTO.english,
                cefrLevel: meaningCefrLevel,
                context: meaningDTO.context,
                examples: meaningDTO.examples ?? []
            )
        }

        // Skip card if no valid meanings
        guard !meanings.isEmpty else {
            return nil
        }

        return VocabCard(
            id: dto.id,
            baseWord: dto.baseWord,
            gender: gender,
            cefrLevel: cefrLevel,
            meanings: meanings
        )
    }
}
