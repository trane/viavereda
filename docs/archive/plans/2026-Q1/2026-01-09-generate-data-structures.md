# Code Generation for ViaVeredaCore Data Structures

**Status:** Draft
**Date:** 2026-01-09
**Author:** Claude (with Andrew Kuhnhausen)

## Overview

Replace runtime JSON parsing of `app-data.json` with build-time Swift code generation. The generator produces static Swift code containing all lemmas, forms, sentences, and presets, eliminating JSON parsing overhead at app launch.

### Goals

1. **Faster app startup** - No JSON parsing, data is compiled into the binary
2. **Type safety** - Compile-time validation of data, type-safe ID wrappers
3. **Swift 6 compliance** - All generated types explicitly `Sendable`
4. **Incremental builds** - Regenerate only when source data changes

### Non-Goals

- CI workflow documentation (out of scope for initial implementation)
- Preserving JSON loading path (big-bang replacement)
- Sampled data variant (`app-data-sampled.json` eliminated)

---

## Architecture

### Package Structure

```
viavereda/
├── Packages/
│   ├── ViaVeredaCore/           ← Domain models, services (existing)
│   ├── ViaVeredaUI/             ← UI components (existing)
│   └── ViaVeredaDataGen/        ← NEW: Code generator package
│       ├── Package.swift
│       ├── Sources/
│       │   ├── ViaVeredaDataGenLib/     ← Generator library
│       │   │   ├── Generator.swift      ← Core generation logic
│       │   │   ├── Models.swift         ← Input JSON DTOs
│       │   │   └── CodeEmitter.swift    ← Swift code output
│       │   ├── viavereda-gen/           ← CLI executable
│       │   │   └── main.swift
│       │   └── ViaVeredaDataGenPlugin/  ← SPM build plugin
│       │       └── plugin.swift
│       └── app-data.json                ← Input data (pipeline output)
├── scripts/
│   └── assemble-app-data.ts     ← Updated to output to ViaVeredaDataGen
└── ViaVeredaApp/
```

### Data Flow

```
┌─────────────────────────────────────────────────────────────────────┐
│  Build Time                                                         │
├─────────────────────────────────────────────────────────────────────┤
│                                                                     │
│  scripts/assemble-app-data.ts                                       │
│          │                                                          │
│          ▼                                                          │
│  Packages/ViaVeredaDataGen/app-data.json                           │
│          │                                                          │
│          ▼  (SPM build plugin)                                      │
│  ViaVeredaDataGenPlugin                                             │
│          │                                                          │
│          ▼  (invokes executable)                                    │
│  viavereda-gen                                                      │
│          │                                                          │
│          ▼                                                          │
│  .build/plugins/outputs/.../ViaVeredaData.swift (generated)        │
│                                                                     │
└─────────────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────────────┐
│  Runtime                                                            │
├─────────────────────────────────────────────────────────────────────┤
│                                                                     │
│  ViaVeredaCore imports ViaVeredaData                                │
│          │                                                          │
│          ▼                                                          │
│  CardLoader.loadCards(from: ViaVeredaData.self)                    │
│          │                                                          │
│          ▼                                                          │
│  [ConjugationCard] (assembled from static data)                    │
│                                                                     │
└─────────────────────────────────────────────────────────────────────┘
```

---

## Generated Code Specification

### File Structure

Single generated file: `ViaVeredaData.swift`

```swift
// DO NOT EDIT
// This file is auto-generated from app-data.json
// Generated: 2026-01-09T12:00:00Z
// Source hash: abc123...

import Foundation

// MARK: - Type-Safe ID Wrappers

public struct LemmaID: Hashable, Codable, Sendable {
    public let rawValue: String
    public init(_ rawValue: String) { self.rawValue = rawValue }
}

public struct FormID: Hashable, Codable, Sendable {
    public let rawValue: String
    public init(_ rawValue: String) { self.rawValue = rawValue }
}

public struct SentenceID: Hashable, Codable, Sendable {
    public let rawValue: String
    public init(_ rawValue: String) { self.rawValue = rawValue }
}

public struct PresetID: Hashable, Codable, Sendable {
    public let rawValue: String
    public init(_ rawValue: String) { self.rawValue = rawValue }
}

// MARK: - Data Types

public struct GeneratedLemma: Sendable {
    public let id: LemmaID
    public let frequencyRank: Int
    public let transitivity: String
}

public struct GeneratedForm: Sendable {
    public let id: FormID
    public let lemma: LemmaID
    public let tense: String
    public let person: String
    public let form: String
    public let cefrLevel: String
}

public struct GeneratedBlank: Sendable {
    public let position: Int
    public let type: String
    public let valid: [GeneratedBlankValidation]
}

public struct GeneratedBlankValidation: Sendable {
    public let lemma: LemmaID
    public let tense: String
}

public struct GeneratedSentence: Sendable {
    public let id: SentenceID
    public let template: String
    public let blanks: [GeneratedBlank]
    public let vocabLevel: String
    public let tags: [String]
    public let sceneSetting: String      // Required if data present
    public let translationNatural: String // Required if data present
}

public struct GeneratedPreset: Sendable {
    public let id: PresetID
    public let name: String
    public let tenses: [String]
    public let verbs: [LemmaID]?    // nil = all verbs
    public let persons: [String]?   // nil = all persons
}

// MARK: - Static Data

public enum ViaVeredaData {

    // MARK: Metadata

    public static let version = "2.0"
    public static let generatedAt = "2026-01-09T12:00:00Z"
    public static let lemmaCount = 173
    public static let formCount = 12456
    public static let sentenceCount = 4523
    public static let presetCount = 24

    // MARK: Lemmas

    public static let lemmas: [GeneratedLemma] = [
        GeneratedLemma(id: LemmaID("ser"), frequencyRank: 1, transitivity: "linking"),
        GeneratedLemma(id: LemmaID("estar"), frequencyRank: 2, transitivity: "linking"),
        // ... ~170 more entries
    ]

    // MARK: Forms

    public static let forms: [GeneratedForm] = [
        GeneratedForm(
            id: FormID("ser-presente-1s"),
            lemma: LemmaID("ser"),
            tense: "presente",
            person: "1s",
            form: "sou",
            cefrLevel: "A1"
        ),
        // ... ~12,000 more entries
    ]

    // MARK: Sentences

    public static let sentences: [GeneratedSentence] = [
        GeneratedSentence(
            id: SentenceID("ser-presente-001"),
            template: "Eu ____ português.",
            blanks: [
                GeneratedBlank(
                    position: 1,
                    type: "form",
                    valid: [GeneratedBlankValidation(lemma: LemmaID("ser"), tense: "presente")]
                )
            ],
            vocabLevel: "A1",
            tags: ["greeting", "introduction"],
            sceneSetting: "No café",
            translationNatural: "I am Portuguese."
        ),
        // ... ~4,500 more entries
    ]

    // MARK: Presets

    public static let presets: [GeneratedPreset] = [
        GeneratedPreset(
            id: PresetID("a1-level-1"),
            name: "A1 - Level 1",
            tenses: ["presente"],
            verbs: [LemmaID("ser"), LemmaID("estar")],
            persons: nil  // all persons
        ),
        // ... ~24 more entries
    ]

    // MARK: Indexes (Lazy Computed)

    public static var formsByLemma: [LemmaID: [FormID]] {
        Dictionary(grouping: forms, by: \.lemma).mapValues { $0.map(\.id) }
    }

    public static var formsByCefr: [String: [FormID]] {
        Dictionary(grouping: forms, by: \.cefrLevel).mapValues { $0.map(\.id) }
    }

    public static var sentencesByForm: [FormID: [SentenceID]] {
        // More complex: iterate sentences, extract form IDs from blanks
        var result: [FormID: [SentenceID]] = [:]
        for sentence in sentences {
            for blank in sentence.blanks where blank.type == "form" {
                for validation in blank.valid {
                    // Find all forms matching this lemma+tense
                    let matchingForms = forms.filter {
                        $0.lemma == validation.lemma && $0.tense == validation.tense
                    }
                    for form in matchingForms {
                        result[form.id, default: []].append(sentence.id)
                    }
                }
            }
        }
        return result
    }
}
```

### Key Design Decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| All static Swift code | Yes | Maximizes type safety, zero-cost runtime access |
| Indexes | Lazy computed properties | Small code footprint, built once on first access |
| Type-safe IDs | `FormID`, `SentenceID`, etc. | Prevents accidental ID mixing |
| Sendable | Explicit conformance | Clear Swift 6 compliance |
| Optional fields | Required if data present | Validates data completeness at build time |
| Preset filter arrays | Nullable (`[T]?`) | `nil` = all, preserves current semantics |
| Single output file | Yes | Simplicity over incremental compilation |

---

## Generator Implementation

### Package.swift

```swift
// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ViaVeredaDataGen",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "ViaVeredaDataGenLib", targets: ["ViaVeredaDataGenLib"]),
        .executable(name: "viavereda-gen", targets: ["viavereda-gen"]),
        .plugin(name: "ViaVeredaDataGenPlugin", targets: ["ViaVeredaDataGenPlugin"]),
    ],
    targets: [
        // Generator library
        .target(
            name: "ViaVeredaDataGenLib",
            dependencies: []
        ),

        // CLI executable
        .executableTarget(
            name: "viavereda-gen",
            dependencies: ["ViaVeredaDataGenLib"]
        ),

        // SPM build plugin
        .plugin(
            name: "ViaVeredaDataGenPlugin",
            capability: .buildTool(),
            dependencies: ["viavereda-gen"]
        ),

        // Tests
        .testTarget(
            name: "ViaVeredaDataGenTests",
            dependencies: ["ViaVeredaDataGenLib"]
        ),
    ]
)
```

### Build Plugin (plugin.swift)

```swift
import PackagePlugin
import Foundation

@main
struct ViaVeredaDataGenPlugin: BuildToolPlugin {
    func createBuildCommands(context: PluginContext, target: Target) async throws -> [Command] {
        guard let sourceTarget = target as? SourceModuleTarget else {
            return []
        }

        // Find app-data.json in source files
        let appDataFile = sourceTarget.sourceFiles.first {
            $0.path.lastComponent == "app-data.json"
        }

        guard let inputFile = appDataFile else {
            // No app-data.json, skip generation
            Diagnostics.remark("No app-data.json found, skipping code generation")
            return []
        }

        let outputDir = context.pluginWorkDirectory
        let outputFile = outputDir.appending("ViaVeredaData.swift")

        let tool = try context.tool(named: "viavereda-gen")

        return [
            .buildCommand(
                displayName: "Generating ViaVeredaData.swift",
                executable: tool.path,
                arguments: [
                    "--input", inputFile.path.string,
                    "--output", outputFile.string,
                ],
                inputFiles: [inputFile.path],
                outputFiles: [outputFile]
            )
        ]
    }
}
```

### CLI Executable (main.swift)

```swift
import Foundation
import ViaVeredaDataGenLib

@main
struct ViaVeredaGenCLI {
    static func main() throws {
        let args = CommandLine.arguments

        // Parse arguments
        guard let inputIndex = args.firstIndex(of: "--input"),
              let outputIndex = args.firstIndex(of: "--output"),
              inputIndex + 1 < args.count,
              outputIndex + 1 < args.count else {
            printUsage()
            exit(1)
        }

        let inputPath = args[inputIndex + 1]
        let outputPath = args[outputIndex + 1]

        // Validate mode
        if args.contains("--validate") {
            try Generator.validate(inputPath: inputPath)
            print("✓ Validation passed")
            return
        }

        // Generate
        try Generator.generate(inputPath: inputPath, outputPath: outputPath)
        print("✓ Generated \(outputPath)")
    }

    static func printUsage() {
        print("""
        Usage: viavereda-gen --input <path> --output <path>
               viavereda-gen --validate --input <path>

        Options:
          --input <path>    Path to app-data.json
          --output <path>   Path for generated Swift file
          --validate        Validate input without generating
        """)
    }
}
```

### Generator Logic (Generator.swift)

```swift
import Foundation

public enum Generator {

    public static func generate(inputPath: String, outputPath: String) throws {
        // 1. Read and decode JSON
        let data = try Data(contentsOf: URL(fileURLWithPath: inputPath))
        let appData = try JSONDecoder().decode(AppDataV2.self, from: data)

        // 2. Validate data
        try validate(appData: appData)

        // 3. Emit Swift code
        let code = CodeEmitter.emit(appData: appData)

        // 4. Write output
        try code.write(toFile: outputPath, atomically: true, encoding: .utf8)
    }

    public static func validate(inputPath: String) throws {
        let data = try Data(contentsOf: URL(fileURLWithPath: inputPath))
        let appData = try JSONDecoder().decode(AppDataV2.self, from: data)
        try validate(appData: appData)
    }

    private static func validate(appData: AppDataV2) throws {
        // Validate tenses are known
        let knownTenses = Set([
            "presente", "preterito-perfeito", "preterito-imperfeito",
            // ... all 23 tenses
        ])

        for form in appData.forms {
            guard knownTenses.contains(form.tense) else {
                throw GeneratorError.unknownTense(form.tense, formId: form.id)
            }
        }

        // Validate CEFR levels
        let knownCefr = Set(["A1", "A2", "B1", "B2", "C1", "C2"])
        for form in appData.forms {
            guard knownCefr.contains(form.cefrLevel) else {
                throw GeneratorError.unknownCefrLevel(form.cefrLevel, formId: form.id)
            }
        }

        // Validate required fields in sentences
        for sentence in appData.sentences {
            // sceneSetting and translationNatural should be present
            // (or we make them optional based on actual data inspection)
        }
    }
}

public enum GeneratorError: Error, LocalizedError {
    case unknownTense(String, formId: String)
    case unknownCefrLevel(String, formId: String)
    case missingRequiredField(String, sentenceId: String)

    public var errorDescription: String? {
        switch self {
        case .unknownTense(let tense, let formId):
            return "Unknown tense '\(tense)' in form '\(formId)'"
        case .unknownCefrLevel(let level, let formId):
            return "Unknown CEFR level '\(level)' in form '\(formId)'"
        case .missingRequiredField(let field, let sentenceId):
            return "Missing required field '\(field)' in sentence '\(sentenceId)'"
        }
    }
}
```

---

## Integration with ViaVeredaCore

### Updated Package.swift

```swift
// Packages/ViaVeredaCore/Package.swift
let package = Package(
    name: "ViaVeredaCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "ViaVeredaCore", targets: ["ViaVeredaCore"]),
    ],
    dependencies: [
        .package(path: "../ViaVeredaDataGen"),
    ],
    targets: [
        .target(
            name: "ViaVeredaCore",
            dependencies: [],
            plugins: [
                .plugin(name: "ViaVeredaDataGenPlugin", package: "ViaVeredaDataGen")
            ]
        ),
        .testTarget(
            name: "ViaVeredaCoreTests",
            dependencies: ["ViaVeredaCore"]
        ),
    ]
)
```

Wait - this won't work as designed. The plugin needs to run in a target that contains `app-data.json`. Let me reconsider...

### Revised Architecture

The generated code needs to be in a target that ViaVeredaCore can depend on. Options:

**Option A: ViaVeredaCore contains app-data.json**
- Pipeline outputs to `Packages/ViaVeredaCore/Sources/app-data.json`
- Plugin generates into ViaVeredaCore's build artifacts
- Generated code is part of ViaVeredaCore

**Option B: Separate ViaVeredaData product**
- ViaVeredaDataGen produces a library product with generated code
- ViaVeredaCore depends on ViaVeredaData library

Going with **Option A** (simpler, fewer packages):

```
Packages/
├── ViaVeredaCore/
│   ├── Package.swift
│   └── Sources/
│       ├── ViaVeredaCore/
│       │   ├── Models/
│       │   ├── Repositories/
│       │   │   └── CardLoader.swift  ← Refactored to use ViaVeredaData
│       │   └── ...
│       └── app-data.json             ← Pipeline output location
└── ViaVeredaDataGen/
    ├── Package.swift
    └── Sources/
        ├── ViaVeredaDataGenLib/
        ├── viavereda-gen/
        └── ViaVeredaDataGenPlugin/
```

### Refactored CardLoader

```swift
// Packages/ViaVeredaCore/Sources/Repositories/CardLoader.swift

import Foundation

public enum CardLoader {

    /// Load conjugation cards from generated static data
    public static func loadCards() -> [ConjugationCard] {
        var cards: [ConjugationCard] = []

        // Group forms by lemma+tense
        let formsByKey = Dictionary(grouping: ViaVeredaData.forms) { form in
            "\(form.lemma.rawValue)-\(form.tense)"
        }

        // Create a card for each lemma+tense combination
        for (key, forms) in formsByKey {
            let parts = key.split(separator: "-", maxSplits: 1)
            guard parts.count == 2 else { continue }

            let lemmaId = String(parts[0])
            let tenseName = String(parts[1])

            guard let tense = Tense(rawValue: tenseName),
                  let lemma = ViaVeredaData.lemmas.first(where: { $0.id.rawValue == lemmaId }) else {
                continue
            }

            // Build conjugation table
            var conjugations: [Person: String] = [:]
            var cefrLevel: CEFRLevel = .A1

            for form in forms {
                guard let person = Person(rawValue: form.person) else { continue }
                conjugations[person] = form.form
                if let level = CEFRLevel(rawValue: form.cefrLevel) {
                    cefrLevel = max(cefrLevel, level)
                }
            }

            // Skip incomplete conjugations
            guard conjugations.count == Person.allCases.count else { continue }

            // Find matching sentences
            let sentenceKey = FormID("\(lemmaId)-\(tenseName)-1s") // Use first person as key
            let matchingSentences = ViaVeredaData.sentences.filter { sentence in
                sentence.blanks.contains { blank in
                    blank.valid.contains { v in
                        v.lemma.rawValue == lemmaId && v.tense == tenseName
                    }
                }
            }

            for sentence in matchingSentences {
                let card = ConjugationCard(
                    id: "\(lemmaId)-\(tenseName)-\(sentence.id.rawValue)",
                    verbId: lemmaId,
                    infinitive: lemmaId, // Could lookup from lemma
                    tense: tense,
                    cefrLevel: cefrLevel,
                    isIrregular: isIrregular(lemmaId),
                    isReflexive: lemmaId.hasSuffix("-se"),
                    sentenceTemplate: sentence.template,
                    conjugations: conjugations,
                    sceneSetting: sentence.sceneSetting,
                    translationNatural: sentence.translationNatural
                )
                cards.append(card)
            }
        }

        return cards
    }

    /// Load presets from generated static data
    public static func loadPresets() -> [Preset] {
        ViaVeredaData.presets.map { p in
            Preset(
                id: p.id.rawValue,
                name: p.name,
                tenses: p.tenses.compactMap { Tense(rawValue: $0) },
                verbs: p.verbs?.map { $0.rawValue },
                persons: p.persons?.compactMap { Person(rawValue: $0) }
            )
        }
    }

    private static func isIrregular(_ lemmaId: String) -> Bool {
        // Known irregular verbs (could be data-driven)
        let irregulars = Set(["ser", "estar", "ter", "haver", "ir", "vir", "ver", "dar", "fazer", "dizer", "poder", "querer", "saber", "pôr", "trazer"])
        return irregulars.contains(lemmaId)
    }
}
```

---

## Migration Plan

### Files to Remove

1. `ViaVeredaApp/Sources/App/AppDataCache.swift` - No longer needed
2. `Data/app-data.json` - Moved to ViaVeredaCore
3. `Data/app-data-sampled.json` - Eliminated entirely
4. `ViaVeredaApp/app-data.json` - Old location

### Files to Modify

1. **`scripts/assemble-app-data.ts`**
   - Change output path to `Packages/ViaVeredaCore/Sources/app-data.json`
   - Remove sampled data generation
   - Remove old output locations

2. **`Packages/ViaVeredaCore/Package.swift`**
   - Add dependency on ViaVeredaDataGen
   - Add plugin to ViaVeredaCore target

3. **`Packages/ViaVeredaCore/Sources/Repositories/CardLoader.swift`**
   - Remove JSON decoding logic
   - Use `ViaVeredaData.*` static properties

4. **`ViaVeredaApp/Sources/App/AppDependencies.swift`**
   - Remove AppDataCache preloading
   - Call `CardLoader.loadCards()` directly (synchronous now)

### Files to Create

1. `Packages/ViaVeredaDataGen/` - Entire new package
2. Documentation updates

---

## Testing Strategy

### Generator Tests

```swift
// ViaVeredaDataGenTests
func testValidAppDataGenerates() throws {
    let input = """
    {"version":"2.0","metadata":{...},"lemmas":[...],...}
    """
    let tempInput = createTempFile(content: input)
    let tempOutput = tempPath()

    try Generator.generate(inputPath: tempInput, outputPath: tempOutput)

    let generated = try String(contentsOfFile: tempOutput)
    XCTAssertTrue(generated.contains("enum ViaVeredaData"))
    XCTAssertTrue(generated.contains("static let lemmas"))
}

func testInvalidTenseFails() throws {
    let input = """
    {"version":"2.0","forms":[{"tense":"invalid-tense",...}],...}
    """

    XCTAssertThrowsError(try Generator.validate(inputPath: createTempFile(content: input))) { error in
        XCTAssertTrue(error.localizedDescription.contains("Unknown tense"))
    }
}
```

### Integration Tests

ViaVeredaCoreTests use production generated data (as decided). Tests verify:
- `CardLoader.loadCards()` returns expected count
- `CardLoader.loadPresets()` returns expected count
- Card properties are correctly populated
- Index queries return expected results

---

## Error Handling

The generator fails the build on any of these conditions:

| Error | Description |
|-------|-------------|
| Unknown tense | Form has tense not in known list |
| Unknown CEFR level | Form has CEFR level not in A1-C2 |
| Missing required field | Sentence missing sceneSetting or translationNatural (if these are required) |
| Malformed JSON | Invalid JSON structure |
| File not found | app-data.json missing |

Build failures produce clear error messages with the offending data ID.

---

## Appendix: Data Statistics

Current app-data.json (production):
- **Lemmas:** 173 verbs
- **Forms:** ~12,456 conjugations
- **Sentences:** ~4,523 sentence templates
- **Presets:** 24 learning levels
- **File size:** ~7MB JSON → ~1.5MB compiled Swift

Expected generated code size: ~15,000-20,000 lines

---

## Open Questions

1. **sceneSetting/translationNatural optionality**: Need to audit actual data to determine if these are always present. If not, make them `String?`.

2. **Irregular verb detection**: Currently hardcoded in CardLoader. Consider adding `isIrregular: Bool` to lemma source data.

3. **Form-to-sentence matching performance**: The lazy `sentencesByForm` computed property iterates all sentences. May want to pre-compute this if access pattern is frequent.
