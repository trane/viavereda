# Revised Code Generation & Data Loading Architecture

**Status:** Draft
**Date:** 2026-01-12
**Author:** Claude (with Andrew Kuhnhausen)
**Supersedes:** `2026-01-09-generate-data-structures.md`

## Executive Summary

Replace the current approach (generating Swift literals for ~12,000 forms) with a cleaner architecture:

1. **ViaVeredaData** - Generate types and enums only (compile-time safety)
2. **ViaVeredaApp** - Own content in SwiftData (fast indexed queries)
3. **Profile first** - Identify actual bottleneck before building

The goal is sub-100ms card selection and compile-time errors when pipeline schema changes.

---

## Problem Statement

### Current State
- App cold start has 1-2 second delay before cards are ready
- ViaVeredaDataGen generates ~20,000 lines of Swift struct literals
- CardLoader assembles 12,000+ forms into ConjugationCards at runtime
- Card selection filters in-memory arrays
- Bottleneck is **unidentified** (not yet profiled)

### Issues with Current Approach
1. **Overkill** - Generating data as Swift code is complex and slow to compile
2. **No indexed queries** - In-memory filtering doesn't scale
3. **Coupling** - Types, enums, and content all bundled together
4. **Unknown bottleneck** - May be optimizing the wrong thing

---

## Goals

| Goal | Measure |
|------|---------|
| Fast card selection | < 100ms from tap to cards displayed |
| Compile-time safety | Build fails if pipeline schema changes incompatibly |
| Fast app startup | Cold start feels instant |
| Simpler architecture | Less generated code, clearer ownership |

### Non-Goals
- Incremental migrations (always regenerate)
- Preserving practice data across schema changes (dev-only app)
- Backwards compatibility with current approach

---

## Phase 1: Profiling

Before implementing any changes, profile to identify the actual bottleneck.

### Profiling Checkpoints

Add timing measurements at these points:

```swift
// 1. ViaVeredaData static initialization
let t1 = CFAbsoluteTimeGetCurrent()
_ = ViaVeredaData.forms.count // Force lazy init
let dataLoadTime = CFAbsoluteTimeGetCurrent() - t1

// 2. CardLoader assembly
let t2 = CFAbsoluteTimeGetCurrent()
let cards = CardLoader.loadConjugationCardsFromGeneratedData()
let assemblyTime = CFAbsoluteTimeGetCurrent() - t2

// 3. SwiftData practice record fetch
let t3 = CFAbsoluteTimeGetCurrent()
let records = try await practiceRepository.getAllRecords()
let fetchTime = CFAbsoluteTimeGetCurrent() - t3

// 4. Card selection/filtering
let t4 = CFAbsoluteTimeGetCurrent()
let sessionCards = cardSelector.selectCardsForSession(...)
let selectionTime = CFAbsoluteTimeGetCurrent() - t4
```

### Instruments Profile

Run Time Profiler in Instruments:
1. Launch app cold
2. Navigate to Practice
3. Identify heaviest stack traces

### Decision Tree Based on Results

```
IF dataLoadTime > 500ms:
    → Content in SwiftData will help (eliminates struct building)

IF assemblyTime > 500ms:
    → Pre-compute card assembly at build time or in DB

IF fetchTime > 500ms:
    → Optimize SwiftData queries, add indexes
    → Consider lazy loading practice records

IF selectionTime > 500ms:
    → SwiftData indexed queries will help
    → Move filtering to database layer

IF all < 100ms individually but total > 1s:
    → Async/parallelization issue
    → Check for main thread blocking
```

---

## Phase 2: Architecture

### Package Structure

```
viavereda/
├── Packages/
│   ├── ViaVeredaData/           ← NEW: Generated types + enums only
│   │   ├── Package.swift
│   │   ├── Sources/
│   │   │   ├── ViaVeredaDataLib/       ← Generator library
│   │   │   │   ├── Generator.swift
│   │   │   │   ├── EnumEmitter.swift
│   │   │   │   └── TypeEmitter.swift
│   │   │   ├── viavereda-gen/          ← CLI executable
│   │   │   │   └── main.swift
│   │   │   └── ViaVeredaDataPlugin/    ← SPM build plugin
│   │   │       └── plugin.swift
│   │   └── GeneratedSources/           ← Plugin output location
│   ├── ViaVeredaCore/           ← Domain logic (imports ViaVeredaData)
│   └── ViaVeredaUI/             ← UI components
├── ViaVeredaApp/
│   ├── Sources/
│   │   ├── Data/
│   │   │   ├── ContentModels.swift     ← @Model classes conforming to protocols
│   │   │   ├── ContentSeeder.swift     ← Database seeding logic
│   │   │   └── SeedData/               ← JSON files from pipeline
│   │   │       ├── forms.json
│   │   │       ├── sentences.json
│   │   │       ├── lemmas.json
│   │   │       └── presets.json
│   │   └── ...
└── scripts/
    └── pipeline outputs → ViaVeredaData/ (schema) + ViaVeredaApp/SeedData/ (content)
```

### Data Flow

```
┌─────────────────────────────────────────────────────────────────────┐
│  Pipeline (TypeScript)                                              │
├─────────────────────────────────────────────────────────────────────┤
│                                                                     │
│  Source Data (conjugator output, sentences, etc.)                   │
│          │                                                          │
│          ├─────────────────────┬────────────────────────────────────┤
│          │                     │                                    │
│          ▼                     ▼                                    │
│  Packages/ViaVeredaData/   ViaVeredaApp/Sources/Data/SeedData/     │
│    └─ schema.json            ├─ forms.json                         │
│       (tenses, persons,      ├─ sentences.json                     │
│        cefr, type shapes)    ├─ lemmas.json                        │
│                              └─ presets.json                        │
└─────────────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────────────┐
│  Build Time (SPM Plugin)                                            │
├─────────────────────────────────────────────────────────────────────┤
│                                                                     │
│  ViaVeredaDataPlugin reads schema.json + data shapes                │
│          │                                                          │
│          ▼                                                          │
│  Generates:                                                         │
│    • Tense enum (with displayName)                                  │
│    • Person enum (with displayName)                                 │
│    • CEFRLevel enum (with displayName)                              │
│    • FormData protocol                                              │
│    • SentenceData protocol                                          │
│    • LemmaData protocol                                             │
│    • PresetData protocol                                            │
│          │                                                          │
│          ▼                                                          │
│  ViaVeredaCore imports ViaVeredaData                                │
│  ViaVeredaApp imports ViaVeredaData + ViaVeredaCore                 │
│                                                                     │
└─────────────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────────────┐
│  Runtime (App Launch)                                               │
├─────────────────────────────────────────────────────────────────────┤
│                                                                     │
│  1. Check content version in DB vs bundled version                  │
│          │                                                          │
│          ▼                                                          │
│  2. If different: Show progress UI, reseed database                 │
│     └─ Transactional: all-or-nothing                                │
│     └─ Delete existing content, insert new                          │
│     └─ Orphaned practice records: log warning, delete               │
│          │                                                          │
│          ▼                                                          │
│  3. Card selection via SwiftData query (indexed)                    │
│     └─ Filter by tense, verb, due status in single query            │
│     └─ No in-memory array filtering                                 │
│          │                                                          │
│          ▼                                                          │
│  4. Ready for practice (< 100ms target)                             │
│                                                                     │
└─────────────────────────────────────────────────────────────────────┘
```

---

## Generated Code Specification

### ViaVeredaData Output

The generator produces Swift code for types and enums only - **no content data**.

#### Enums (from schema.json)

```swift
// Generated from schema.json
// DO NOT EDIT - Generated by viavereda-gen

import Foundation

// MARK: - Tense

public enum Tense: String, Codable, CaseIterable, Sendable {
    case presente = "presente"
    case preteritoPerfeito = "preterito-perfeito"
    case preteritoImperfeito = "preterito-imperfeito"
    // ... all tenses from schema

    public var displayName: String {
        switch self {
        case .presente: return "Presente"
        case .preteritoPerfeito: return "Pretérito Perfeito"
        case .preteritoImperfeito: return "Pretérito Imperfeito"
        // ... from schema displayNames
        }
    }
}

// MARK: - Person

public enum Person: String, Codable, CaseIterable, Sendable {
    case firstSingular = "1s"
    case thirdSingular = "3s"
    case firstPlural = "1p"
    case thirdPlural = "3p"

    public var displayName: String {
        switch self {
        case .firstSingular: return "Eu"
        case .thirdSingular: return "Ele/Ela"
        case .firstPlural: return "Nós"
        case .thirdPlural: return "Eles/Elas"
        }
    }
}

// MARK: - CEFRLevel

public enum CEFRLevel: String, Codable, CaseIterable, Sendable, Comparable {
    case a1 = "A1"
    case a2 = "A2"
    case b1 = "B1"
    case b2 = "B2"
    case c1 = "C1"
    case c2 = "C2"

    public var displayName: String { rawValue }

    public static func < (lhs: CEFRLevel, rhs: CEFRLevel) -> Bool {
        allCases.firstIndex(of: lhs)! < allCases.firstIndex(of: rhs)!
    }
}
```

#### Type-Safe ID Wrappers

```swift
// MARK: - ID Types

public struct LemmaID: Hashable, Codable, Sendable, ExpressibleByStringLiteral {
    public let rawValue: String
    public init(_ rawValue: String) { self.rawValue = rawValue }
    public init(stringLiteral value: String) { self.rawValue = value }
}

public struct FormID: Hashable, Codable, Sendable, ExpressibleByStringLiteral {
    public let rawValue: String
    public init(_ rawValue: String) { self.rawValue = rawValue }
    public init(stringLiteral value: String) { self.rawValue = value }
}

public struct SentenceID: Hashable, Codable, Sendable, ExpressibleByStringLiteral {
    public let rawValue: String
    public init(_ rawValue: String) { self.rawValue = rawValue }
    public init(stringLiteral value: String) { self.rawValue = value }
}

public struct PresetID: Hashable, Codable, Sendable, ExpressibleByStringLiteral {
    public let rawValue: String
    public init(_ rawValue: String) { self.rawValue = rawValue }
    public init(stringLiteral value: String) { self.rawValue = value }
}
```

#### Data Protocols (for SwiftData conformance)

```swift
// MARK: - Data Protocols

/// Protocol for lemma data. Conform with @Model in ViaVeredaApp.
public protocol LemmaData {
    var id: String { get }
    var frequencyRank: Int { get }
    var transitivity: String { get }
    var isIrregular: Bool { get }
}

/// Protocol for form data. Conform with @Model in ViaVeredaApp.
public protocol FormData {
    var id: String { get }
    var lemmaId: String { get }
    var tense: String { get }
    var person: String { get }
    var form: String { get }
    var cefrLevel: String { get }
}

/// Protocol for sentence data. Conform with @Model in ViaVeredaApp.
public protocol SentenceData {
    var id: String { get }
    var template: String { get }
    var vocabLevel: String { get }
    var sceneSetting: String? { get }
    var translationNatural: String? { get }
    // blanks handled separately due to SwiftData limitations
}

/// Protocol for preset data. Conform with @Model in ViaVeredaApp.
public protocol PresetData {
    var id: String { get }
    var name: String { get }
    var tenses: [String] { get }
    var verbs: [String]? { get }
    var persons: [String]? { get }
}
```

### ViaVeredaApp SwiftData Models

```swift
// ViaVeredaApp/Sources/Data/ContentModels.swift

import SwiftData
import ViaVeredaData

@Model
final class StoredForm: FormData {
    @Attribute(.unique) var id: String
    var lemmaId: String
    var tense: String
    var person: String
    var form: String
    var cefrLevel: String

    // Convenience accessors using generated enums
    var tenseEnum: Tense? { Tense(rawValue: tense) }
    var personEnum: Person? { Person(rawValue: person) }
    var cefrEnum: CEFRLevel? { CEFRLevel(rawValue: cefrLevel) }

    init(id: String, lemmaId: String, tense: String, person: String, form: String, cefrLevel: String) {
        self.id = id
        self.lemmaId = lemmaId
        self.tense = tense
        self.person = person
        self.form = form
        self.cefrLevel = cefrLevel
    }
}

@Model
final class StoredSentence: SentenceData {
    @Attribute(.unique) var id: String
    var template: String
    var vocabLevel: String
    var sceneSetting: String?
    var translationNatural: String?
    var lemmaId: String  // For querying sentences by verb
    var tense: String    // For querying sentences by tense

    init(id: String, template: String, vocabLevel: String, sceneSetting: String?,
         translationNatural: String?, lemmaId: String, tense: String) {
        self.id = id
        self.template = template
        self.vocabLevel = vocabLevel
        self.sceneSetting = sceneSetting
        self.translationNatural = translationNatural
        self.lemmaId = lemmaId
        self.tense = tense
    }
}

// ... similar for StoredLemma, StoredPreset
```

---

## Schema.json Specification

The pipeline generates `schema.json` defining valid enum values and display names:

```json
{
  "version": "1.0.0",
  "contentHash": "sha256:abc123...",
  "tenses": [
    { "rawValue": "presente", "caseName": "presente", "displayName": "Presente" },
    { "rawValue": "preterito-perfeito", "caseName": "preteritoPerfeito", "displayName": "Pretérito Perfeito" },
    { "rawValue": "preterito-imperfeito", "caseName": "preteritoImperfeito", "displayName": "Pretérito Imperfeito" }
    // ... all tenses
  ],
  "persons": [
    { "rawValue": "1s", "caseName": "firstSingular", "displayName": "Eu" },
    { "rawValue": "3s", "caseName": "thirdSingular", "displayName": "Ele/Ela" },
    { "rawValue": "1p", "caseName": "firstPlural", "displayName": "Nós" },
    { "rawValue": "3p", "caseName": "thirdPlural", "displayName": "Eles/Elas" }
  ],
  "cefrLevels": [
    { "rawValue": "A1", "caseName": "a1", "displayName": "A1" },
    { "rawValue": "A2", "caseName": "a2", "displayName": "A2" },
    { "rawValue": "B1", "caseName": "b1", "displayName": "B1" },
    { "rawValue": "B2", "caseName": "b2", "displayName": "B2" },
    { "rawValue": "C1", "caseName": "c1", "displayName": "C1" },
    { "rawValue": "C2", "caseName": "c2", "displayName": "C2" }
  ],
  "types": {
    "form": {
      "fields": [
        { "name": "id", "type": "String" },
        { "name": "lemmaId", "type": "String" },
        { "name": "tense", "type": "String" },
        { "name": "person", "type": "String" },
        { "name": "form", "type": "String" },
        { "name": "cefrLevel", "type": "String" }
      ]
    },
    "sentence": {
      "fields": [
        { "name": "id", "type": "String" },
        { "name": "template", "type": "String" },
        { "name": "vocabLevel", "type": "String" },
        { "name": "sceneSetting", "type": "String?" },
        { "name": "translationNatural", "type": "String?" }
      ]
    }
    // ... other types
  }
}
```

---

## Content Seeding

### Version Detection

```swift
// ViaVeredaApp/Sources/Data/ContentSeeder.swift

actor ContentSeeder {
    private let modelContainer: ModelContainer

    /// Check if reseed is needed
    func needsReseed() async -> Bool {
        let bundledVersion = BundledContent.version
        let bundledHash = BundledContent.contentHash

        let storedVersion = await getStoredVersion()
        let storedHash = await getStoredHash()

        // Reseed if version or hash differs
        return storedVersion != bundledVersion || storedHash != bundledHash
    }

    /// Perform full reseed (transactional)
    func reseed(progress: @escaping (Double) -> Void) async throws {
        let context = ModelContext(modelContainer)

        // Delete all existing content
        try context.delete(model: StoredForm.self)
        try context.delete(model: StoredSentence.self)
        try context.delete(model: StoredLemma.self)
        try context.delete(model: StoredPreset.self)

        // Clean up orphaned practice records
        try await cleanOrphanedPracticeRecords(context: context)

        // Load and insert new content
        let forms = try BundledContent.loadForms()
        let sentences = try BundledContent.loadSentences()
        let lemmas = try BundledContent.loadLemmas()
        let presets = try BundledContent.loadPresets()

        let totalItems = forms.count + sentences.count + lemmas.count + presets.count
        var processed = 0

        for form in forms {
            context.insert(StoredForm(from: form))
            processed += 1
            progress(Double(processed) / Double(totalItems))
        }

        // ... insert sentences, lemmas, presets

        // Store new version/hash
        await setStoredVersion(BundledContent.version)
        await setStoredHash(BundledContent.contentHash)

        // Commit transaction
        try context.save()
    }

    private func cleanOrphanedPracticeRecords(context: ModelContext) async throws {
        // Find practice records whose cardId doesn't match any content
        // Log warning and delete
    }
}
```

### Stable Card IDs

Cards use deterministic IDs based on natural key:

```swift
// Card ID = "{lemmaId}-{tense}-{sentenceId}"
// Example: "falar-presente-sent_001"

// This ensures the same card always has the same ID
// Practice records survive content regeneration
```

---

## Card Selection (SwiftData Query)

Replace in-memory filtering with indexed database query:

```swift
// ViaVeredaApp/Sources/Features/Practice/CardRepository.swift

actor CardRepository {
    private let modelContext: ModelContext

    /// Select cards for a practice session
    func selectSessionCards(
        preset: StoredPreset?,
        practiceRecords: [String: PracticeRecord],
        maxCards: Int
    ) async throws -> [SessionCard] {

        // Build predicate based on preset
        var predicates: [Predicate<StoredSentence>] = []

        if let preset = preset {
            // Filter by tenses
            let tenses = preset.tenses
            predicates.append(#Predicate { sentence in
                tenses.contains(sentence.tense)
            })

            // Filter by verbs if specified
            if let verbs = preset.verbs {
                predicates.append(#Predicate { sentence in
                    verbs.contains(sentence.lemmaId)
                })
            }
        }

        // Combine predicates
        let combinedPredicate = predicates.reduce(#Predicate { _ in true }) { acc, pred in
            #Predicate { sentence in
                acc.evaluate(sentence) && pred.evaluate(sentence)
            }
        }

        // Fetch matching sentences
        let descriptor = FetchDescriptor<StoredSentence>(
            predicate: combinedPredicate
        )
        let sentences = try modelContext.fetch(descriptor)

        // Separate into due and new
        let (due, new) = sentences.partitioned { sentence in
            guard let record = practiceRecords[sentence.id] else { return false }
            return record.isDue
        }

        // Sort due by oldest first, shuffle new
        let sortedDue = due.sorted { ($0.nextDueDate ?? .distantPast) < ($1.nextDueDate ?? .distantPast) }
        let shuffledNew = new.shuffled()

        // Take up to maxCards
        let selected = Array((sortedDue + shuffledNew).prefix(maxCards))

        // Build SessionCards with form data
        return try await buildSessionCards(from: selected)
    }
}
```

---

## Migration from Current Architecture

### Files to Create

| File | Purpose |
|------|---------|
| `Packages/ViaVeredaData/` | New package (generator + types) |
| `ViaVeredaApp/Sources/Data/ContentModels.swift` | SwiftData @Model classes |
| `ViaVeredaApp/Sources/Data/ContentSeeder.swift` | Seeding logic |
| `ViaVeredaApp/Sources/Data/BundledContent.swift` | Load JSON from bundle |
| `ViaVeredaApp/Sources/Data/SeedData/*.json` | Content JSON files |
| `scripts/generate-schema.ts` | Outputs schema.json |

### Files to Modify

| File | Change |
|------|--------|
| `scripts/assemble-app-data.ts` | Output separate files + schema.json |
| `Packages/ViaVeredaCore/Package.swift` | Depend on ViaVeredaData |
| `Packages/ViaVeredaCore/Sources/Models/Tense.swift` | Delete (now generated) |
| `Packages/ViaVeredaCore/Sources/Models/Person.swift` | Delete (now generated) |
| `ViaVeredaApp/Sources/App/AppDependencies.swift` | Add seeding on launch |
| `ViaVeredaApp/Sources/Features/Home/HomeViewModel.swift` | Use new CardRepository |

### Files to Remove

| File | Reason |
|------|--------|
| `Packages/ViaVeredaDataGen/` | Replaced by ViaVeredaData |
| `Packages/ViaVeredaCore/Sources/app-data.json` | Content moves to ViaVeredaApp |
| `ViaVeredaApp/Sources/App/AppDataCache.swift` | Replaced by SwiftData |
| `Packages/ViaVeredaCore/Sources/Repositories/CardLoader.swift` | Replaced by CardRepository |

---

## Implementation Phases

### Phase 1: Profile (Do First)
1. Add timing logs at checkpoints
2. Run Instruments Time Profiler
3. Document findings
4. Decide which optimizations matter

### Phase 2a: ViaVeredaData Package
1. Create new package structure
2. Implement schema.json parser
3. Implement enum generator
4. Implement type/protocol generator
5. Create SPM build plugin
6. Test that generated code compiles

### Phase 2b: Pipeline Updates
1. Modify assemble-app-data.ts to output separate files
2. Add schema.json generation
3. Output to ViaVeredaData/ and ViaVeredaApp/SeedData/

### Phase 2c: ViaVeredaApp SwiftData
1. Create @Model classes conforming to protocols
2. Implement ContentSeeder
3. Add seeding UI (progress indicator)
4. Implement CardRepository with indexed queries

### Phase 2d: Integration
1. Update ViaVeredaCore to import ViaVeredaData
2. Remove old Tense/Person/CEFRLevel enums
3. Update CardSelector to use CardRepository
4. Remove AppDataCache and CardLoader
5. End-to-end testing

### Phase 3: Cleanup
1. Remove ViaVeredaDataGen package
2. Update documentation
3. Remove old data files

---

## Validation Checklist

- [ ] Profiling complete, bottleneck identified
- [ ] Generated enums match current behavior
- [ ] Schema changes cause compile errors in Core
- [ ] SwiftData seeding completes in < 3s
- [ ] Card selection completes in < 100ms
- [ ] Practice records survive content regeneration
- [ ] Orphaned records logged and cleaned
- [ ] Progress UI shown during seeding

---

## Open Questions (Resolved)

| Question | Decision |
|----------|----------|
| Where does content live? | ViaVeredaApp (SwiftData) |
| Where do types live? | ViaVeredaData (generated) |
| Migrations? | No - always regenerate |
| Stable IDs? | Deterministic: `{lemmaId}-{tense}-{sentenceId}` |
| Orphaned records? | Log warning, delete |
| Version detection? | SemVer + content hash |
| Profiling first? | Yes |

---

## Appendix: Decision Rationale

### Why Not Keep Swift Literals?

The current approach generates ~20,000 lines of struct initializers. Problems:
- Slow to compile (chunking workaround needed)
- Data and types coupled together
- No indexed queries (everything in-memory)
- Overkill for the actual need (type safety)

### Why SwiftData for Content?

- Indexed queries for fast filtering
- Already used for practice records (same container)
- Apple's recommended persistence layer
- Supports lazy loading if needed later

### Why Generate Protocols Not @Model?

- @Model requires SwiftData import, inappropriate for ViaVeredaData
- Protocols define the contract, App implements storage
- Flexibility to change storage layer later
- Cleaner separation of concerns

### Why Always Regenerate?

- Simpler than incremental migrations
- Dev-only app, no production users
- Stable IDs preserve practice records
- Content changes are infrequent
