import Foundation
import ViaVeredaCore

/// Actor that caches app data loaded from app-data.json (or app-data-sampled.json for test builds).
/// Designed for eager loading at app launch to eliminate parsing delays.
///
/// To use sampled data for faster test builds:
/// 1. Add `USE_SAMPLED_DATA` to Swift Compiler - Custom Flags in target's build settings
/// 2. Or set the `USE_SAMPLED_DATA` environment variable
public actor AppDataCache {
    public static let shared = AppDataCache()

    private var cards: [ConjugationCard]?
    private var vocabCards: [VocabCard]?
    private var presets: [Preset]?
    private var isLoading = false
    private var loadContinuations: [CheckedContinuation<Void, Never>] = []

    /// The data file to load (determined at init based on build config)
    private let dataFileName: String

    private init() {
        #if USE_SAMPLED_DATA
        self.dataFileName = "app-data-sampled"
        #else
        // Also check environment variable for flexibility
        if ProcessInfo.processInfo.environment["USE_SAMPLED_DATA"] != nil {
            self.dataFileName = "app-data-sampled"
        } else {
            self.dataFileName = "app-data"
        }
        #endif
    }

    /// Preload data immediately. Call this at app launch.
    /// Safe to call multiple times - only loads once.
    public func preload() async {
        // If already loaded, return immediately
        if cards != nil { return }

        // If already loading, wait for completion
        if isLoading {
            await withCheckedContinuation { continuation in
                loadContinuations.append(continuation)
            }
            return
        }

        // Start loading
        isLoading = true

        do {
            guard let url = Bundle.main.url(forResource: dataFileName, withExtension: "json") else {
                print("❌ AppDataCache: \(dataFileName).json not found in bundle")
                isLoading = false
                resumeWaiters()
                return
            }
            print("⏱️ ═══════════════════════════════════════════════════════════")
            print("⏱️ [AppDataCache] preload() STARTED - \(dataFileName).json")
            print("⏱️ ═══════════════════════════════════════════════════════════")

            let totalStart = CFAbsoluteTimeGetCurrent()

            // 1. Load file data (I/O operation)
            let ioStart = CFAbsoluteTimeGetCurrent()
            let data = try Data(contentsOf: url)
            let ioTime = (CFAbsoluteTimeGetCurrent() - ioStart) * 1000
            print("⏱️ [AppDataCache] File I/O: \(String(format: "%.2f", ioTime))ms (\(data.count) bytes)")

            // 2. Parse cards and presets
            let parseStart = CFAbsoluteTimeGetCurrent()
            let (parsedCards, parsedPresets) = try parseAppData(from: data)
            let parseTime = (CFAbsoluteTimeGetCurrent() - parseStart) * 1000
            print("⏱️ [AppDataCache] Parse conjugation: \(String(format: "%.2f", parseTime))ms")

            self.cards = parsedCards
            self.presets = parsedPresets

            // 3. Load vocab cards from separate file
            let vocabStart = CFAbsoluteTimeGetCurrent()
            let parsedVocabCards = loadVocabCardsFromBundle()
            let vocabTime = (CFAbsoluteTimeGetCurrent() - vocabStart) * 1000
            print("⏱️ [AppDataCache] Parse vocab: \(String(format: "%.2f", vocabTime))ms (\(parsedVocabCards.count) cards)")

            self.vocabCards = parsedVocabCards

            let totalTime = (CFAbsoluteTimeGetCurrent() - totalStart) * 1000
            print("⏱️ ═══════════════════════════════════════════════════════════")
            print("⏱️ [AppDataCache] preload() TOTAL: \(String(format: "%.2f", totalTime))ms")
            print("⏱️   File I/O:      \(String(format: "%7.2f", ioTime))ms")
            print("⏱️   Parse conj:    \(String(format: "%7.2f", parseTime))ms")
            print("⏱️   Parse vocab:   \(String(format: "%7.2f", vocabTime))ms")
            print("⏱️   Result:   \(parsedCards.count) conjugation cards, \(parsedVocabCards.count) vocab cards, \(parsedPresets.count) presets")
            print("⏱️ ═══════════════════════════════════════════════════════════")

        } catch {
            print("❌ AppDataCache: Failed to load data: \(error)")
        }

        isLoading = false
        resumeWaiters()
    }

    /// Get cached cards. Waits for preload if not yet complete.
    public func getCards() async -> [ConjugationCard] {
        if cards == nil {
            await preload()
        }
        return cards ?? []
    }

    /// Get cached presets. Waits for preload if not yet complete.
    public func getPresets() async -> [Preset] {
        if presets == nil {
            await preload()
        }
        return presets ?? []
    }

    /// Get cached vocab cards. Waits for preload if not yet complete.
    public func getVocabCards() async -> [VocabCard] {
        if vocabCards == nil {
            await preload()
        }
        return vocabCards ?? []
    }

    /// Check if data is loaded (non-blocking)
    public func isLoaded() -> Bool {
        cards != nil
    }

    // MARK: - Private

    private func resumeWaiters() {
        for continuation in loadContinuations {
            continuation.resume()
        }
        loadContinuations.removeAll()
    }

    /// Parse app data in a single pass, extracting both cards and presets
    private func parseAppData(from data: Data) throws -> ([ConjugationCard], [Preset]) {
        let cards = try CardLoader.loadConjugationCardsFromAppData(from: data)
        let presets = try CardLoader.loadPresetsFromAppData(from: data)
        return (cards, presets)
    }

    /// Load vocab cards from the vocab-data.json file in the bundle
    private func loadVocabCardsFromBundle() -> [VocabCard] {
        do {
            return try VocabCardLoader.loadVocabCards(fromBundle: Bundle.main, fileName: "vocab-data")
        } catch {
            print("⚠️ [AppDataCache] Vocab data not found or invalid: \(error)")
            return []
        }
    }
}
