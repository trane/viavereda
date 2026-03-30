# CEFR Presets Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Add CEFR preset selection to filter practice cards by tense and verb combinations with knowledge score display.

**Architecture:** Pipeline transforms `cefr_presets.json` into `app-data.json`. Swift models parse presets and filter cards. Settings UI replaces CEFR toggles with preset picker.

**Tech Stack:** Node.js TypeScript pipeline, Swift/SwiftUI iOS app, Swift Testing framework

---

## Task 1: Add Tense Display Name Mappings

**Files:**
- Create: `scripts/lib/tense-mappings.ts`
- Test: `scripts/tests/tense-mappings.test.ts`

**Step 1: Write the test file**

```typescript
// scripts/tests/tense-mappings.test.ts
import { describe, it } from 'node:test';
import assert from 'node:assert';
import { displayNameToId, idToDisplayName, TENSE_MAPPINGS } from '../lib/tense-mappings.ts';

describe('tense-mappings', () => {
  it('maps display names to IDs', () => {
    assert.strictEqual(displayNameToId('Presente'), 'presente');
    assert.strictEqual(displayNameToId('Pretérito Perfeito'), 'preterito-perfeito');
    assert.strictEqual(displayNameToId('Presente Contínuo'), 'presente-continuo');
  });

  it('maps IDs to display names', () => {
    assert.strictEqual(idToDisplayName('presente'), 'Presente');
    assert.strictEqual(idToDisplayName('preterito-perfeito'), 'Pretérito Perfeito');
  });

  it('returns undefined for unknown mappings', () => {
    assert.strictEqual(displayNameToId('Unknown Tense'), undefined);
    assert.strictEqual(idToDisplayName('unknown-tense'), undefined);
  });

  it('includes all required tenses from cefr_presets.json', () => {
    const requiredTenses = [
      'Presente', 'Pretérito Perfeito', 'Pretérito Imperfeito',
      'Presente Contínuo', 'Passado Contínuo', 'Imperativo Afirmativo',
      'Imperativo Negativo', 'Futuro do Presente', 'Futuro do Pretérito',
      'Presente do Subjuntivo', 'Pretérito Imperfeito do Subjuntivo',
      'Futuro do Subjuntivo', 'Infinitivo Pessoal',
      'Pretérito Perfeito Composto', 'Pretérito Mais-que-perfeito Composto',
      'Presente Contínuo do Subjuntivo', 'Passado Contínuo do Subjuntivo',
      'Futuro Contínuo', 'Futuro Contínuo do Subjuntivo',
      'Pretérito Perfeito do Subjuntivo', 'Futuro do Presente Composto',
      'Futuro do Pretérito Composto', 'Pretérito Mais-que-perfeito do Subjuntivo',
      'Futuro Composto do Subjuntivo', 'Infinitivo Pessoal Composto'
    ];

    for (const tense of requiredTenses) {
      assert.ok(displayNameToId(tense) !== undefined, `Missing mapping for: ${tense}`);
    }
  });
});
```

**Step 2: Run test to verify it fails**

Run: `cd scripts && node --test tests/tense-mappings.test.ts`
Expected: FAIL with "Cannot find module"

**Step 3: Write the implementation**

```typescript
// scripts/lib/tense-mappings.ts

export const TENSE_MAPPINGS: Record<string, string> = {
  // Simple indicative tenses
  'Presente': 'presente',
  'Pretérito Perfeito': 'preterito-perfeito',
  'Pretérito Imperfeito': 'preterito-imperfeito',
  'Futuro do Presente': 'futuro-do-presente',
  'Futuro do Pretérito': 'futuro-do-preterito',

  // Subjunctive tenses
  'Presente do Subjuntivo': 'presente-do-subjuntivo',
  'Pretérito Imperfeito do Subjuntivo': 'preterito-imperfeito-do-subjuntivo',
  'Futuro do Subjuntivo': 'futuro-do-subjuntivo',

  // Imperative
  'Imperativo Afirmativo': 'imperativo-afirmativo',
  'Imperativo Negativo': 'imperativo-negativo',

  // Continuous tenses (new)
  'Presente Contínuo': 'presente-continuo',
  'Passado Contínuo': 'passado-continuo',
  'Presente Contínuo do Subjuntivo': 'presente-continuo-do-subjuntivo',
  'Passado Contínuo do Subjuntivo': 'passado-continuo-do-subjuntivo',
  'Futuro Contínuo': 'futuro-continuo',
  'Futuro Contínuo do Subjuntivo': 'futuro-continuo-do-subjuntivo',

  // Compound tenses
  'Pretérito Perfeito Composto': 'preterito-perfeito-composto',
  'Pretérito Mais-que-perfeito Composto': 'mais-que-perfeito-composto',
  'Pretérito Perfeito do Subjuntivo': 'preterito-perfeito-do-subjuntivo',
  'Futuro do Presente Composto': 'futuro-do-presente-composto',
  'Futuro do Pretérito Composto': 'futuro-do-preterito-composto',
  'Pretérito Mais-que-perfeito do Subjuntivo': 'preterito-mais-que-perfeito-do-subjuntivo',
  'Futuro Composto do Subjuntivo': 'futuro-composto-do-subjuntivo',

  // Infinitive
  'Infinitivo Pessoal': 'infinitivo-pessoal',
  'Infinitivo Pessoal Composto': 'infinitivo-pessoal-composto',
};

const REVERSE_MAPPINGS: Record<string, string> = Object.fromEntries(
  Object.entries(TENSE_MAPPINGS).map(([k, v]) => [v, k])
);

export function displayNameToId(displayName: string): string | undefined {
  return TENSE_MAPPINGS[displayName];
}

export function idToDisplayName(id: string): string | undefined {
  return REVERSE_MAPPINGS[id];
}
```

**Step 4: Run test to verify it passes**

Run: `cd scripts && node --test tests/tense-mappings.test.ts`
Expected: PASS

**Step 5: Commit**

```bash
git add scripts/lib/tense-mappings.ts scripts/tests/tense-mappings.test.ts
git commit -m "feat(pipeline): add tense display name mappings"
```

---

## Task 2: Extend Compound Tense Generation

**Files:**
- Modify: `scripts/generate-compounds.ts`
- Modify: `scripts/lib/dataset-types.ts` (if needed)

**Step 1: Read current generate-compounds.ts and understand the pattern**

The file generates compound tenses using `ter` + participle. We need to extend it for:
- Continuous tenses: `estar` + gerund
- Additional compound subjunctives

**Step 2: Add continuous tense generation**

Add to `scripts/generate-compounds.ts` after existing compound logic:

```typescript
/** Tenses used to form continuous tenses */
const CONTINUOUS_BASE_TENSES = [
  'presente',
  'preterito-imperfeito',
  'futuro-do-presente',
  'presente-do-subjuntivo',
  'preterito-imperfeito-do-subjuntivo',
  'futuro-do-subjuntivo'
];

/** Mapping from base tense to continuous tense name */
const CONTINUOUS_TENSE_NAMES: Record<string, string> = {
  'presente': 'presente-continuo',
  'preterito-imperfeito': 'passado-continuo',
  'futuro-do-presente': 'futuro-continuo',
  'presente-do-subjuntivo': 'presente-continuo-do-subjuntivo',
  'preterito-imperfeito-do-subjuntivo': 'passado-continuo-do-subjuntivo',
  'futuro-do-subjuntivo': 'futuro-continuo-do-subjuntivo'
};

/** Load estar conjugations (auxiliary for continuous) */
async function loadEstarConjugations(): Promise<Conjugation> {
  const estarPath = join(datasetPaths.source.conjugations, 'estar.json');
  const content = await readFile(estarPath, 'utf-8');
  return JSON.parse(content);
}

/** Get gerund from conjugation */
function getGerund(conjugation: Conjugation): string {
  return conjugation.gerund;
}

/** Generate continuous forms for a tense */
function generateContinuousForms(estarForms: PersonForms, gerund: string): PersonForms {
  const continuous: any = {};

  for (const person of ['1s', '3s', '1p', '3p'] as PersonCode[]) {
    const auxiliaryForm = estarForms[person];
    if (auxiliaryForm === null) {
      continuous[person] = null;
    } else {
      continuous[person] = `${auxiliaryForm} ${gerund}`;
    }
  }

  return continuous;
}
```

**Step 3: Update generateVerbCompounds to include continuous**

```typescript
async function generateVerbCompounds(
  conjugation: Conjugation,
  ter: Conjugation,
  estar: Conjugation
): Promise<ExpandedConjugation> {
  const compound: any = {};
  const participle = getParticiple(conjugation);
  const gerund = getGerund(conjugation);

  // Existing compound tenses (ter + participle)
  for (const simpleTense of SIMPLE_TENSES_FOR_COMPOUNDS) {
    const compoundTenseName = COMPOUND_TENSE_NAMES[simpleTense];
    const terForms = ter.tenses[simpleTense];

    if (terForms) {
      compound[compoundTenseName] = generateCompoundForms(terForms, participle);
    }
  }

  // Continuous tenses (estar + gerund)
  for (const baseTense of CONTINUOUS_BASE_TENSES) {
    const continuousTenseName = CONTINUOUS_TENSE_NAMES[baseTense];
    const estarForms = estar.tenses[baseTense];

    if (estarForms) {
      compound[continuousTenseName] = generateContinuousForms(estarForms, gerund);
    }
  }

  return {
    lemma: conjugation.lemma,
    simple: conjugation.tenses,
    compound,
    participle: conjugation.participle
  };
}
```

**Step 4: Update main function to load estar**

```typescript
export async function generateCompounds() {
  console.log('Generating compound and continuous tenses...');

  await ensureDatasetDirectories();

  const ter = await loadTerConjugations();
  const estar = await loadEstarConjugations();
  const conjugationFiles = await readdir(datasetPaths.source.conjugations);

  for (const file of conjugationFiles) {
    if (!file.endsWith('.json')) continue;

    const content = await readFile(join(datasetPaths.source.conjugations, file), 'utf-8');
    const conjugation: Conjugation = JSON.parse(content);

    const expanded = await generateVerbCompounds(conjugation, ter, estar);

    const outputPath = join(datasetPaths.derived.conjugationsExpanded, file);
    await writeFile(outputPath, JSON.stringify(expanded, null, 2));
  }

  console.log(`Generated compound/continuous tenses for ${conjugationFiles.length} verbs`);
}
```

**Step 5: Run pipeline to verify generation works**

Run: `cd scripts && node generate-compounds.ts`
Expected: Generates expanded conjugation files with continuous tenses

**Step 6: Commit**

```bash
git add scripts/generate-compounds.ts
git commit -m "feat(pipeline): generate continuous tenses (estar + gerund)"
```

---

## Task 3: Create Preset Transformation Script

**Files:**
- Create: `scripts/transform-presets.ts`
- Test: `scripts/tests/transform-presets.test.ts`

**Step 1: Write the test file**

```typescript
// scripts/tests/transform-presets.test.ts
import { describe, it } from 'node:test';
import assert from 'node:assert';
import { transformPresets, type SourcePreset, type OutputPreset } from '../transform-presets.ts';

describe('transform-presets', () => {
  it('transforms preset name to kebab-case id', () => {
    const source: SourcePreset[] = [{
      preset: 'A1 - level 1',
      tenses: ['Presente'],
      verbs: ['ser', 'estar']
    }];

    const result = transformPresets(source);

    assert.strictEqual(result[0].id, 'a1-level-1');
    assert.strictEqual(result[0].name, 'A1 - level 1');
  });

  it('maps display tense names to IDs', () => {
    const source: SourcePreset[] = [{
      preset: 'A1 - level 1',
      tenses: ['Presente', 'Pretérito Perfeito'],
      verbs: ['ser']
    }];

    const result = transformPresets(source);

    assert.deepStrictEqual(result[0].tenses, ['presente', 'preterito-perfeito']);
  });

  it('preserves verbs array for A1/A2 presets', () => {
    const source: SourcePreset[] = [{
      preset: 'A1 - level 1',
      tenses: ['Presente'],
      verbs: ['ser', 'estar', 'ter']
    }];

    const result = transformPresets(source);

    assert.deepStrictEqual(result[0].verbs, ['ser', 'estar', 'ter']);
  });

  it('sets verbs to null for B1/B2 presets without verbs', () => {
    const source: SourcePreset[] = [{
      preset: 'B1 - level 1',
      tenses: ['Presente']
    }];

    const result = transformPresets(source);

    assert.strictEqual(result[0].verbs, null);
  });

  it('sets persons to null for all presets', () => {
    const source: SourcePreset[] = [{
      preset: 'A1 - level 1',
      tenses: ['Presente'],
      verbs: ['ser']
    }];

    const result = transformPresets(source);

    assert.strictEqual(result[0].persons, null);
  });

  it('throws error for unknown tense', () => {
    const source: SourcePreset[] = [{
      preset: 'A1 - level 1',
      tenses: ['Unknown Tense'],
      verbs: ['ser']
    }];

    assert.throws(() => transformPresets(source), /Unknown tense/);
  });
});
```

**Step 2: Run test to verify it fails**

Run: `cd scripts && node --test tests/transform-presets.test.ts`
Expected: FAIL with "Cannot find module"

**Step 3: Write the implementation**

```typescript
// scripts/transform-presets.ts
import { readFile, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { dirname } from 'node:path';
import { displayNameToId } from './lib/tense-mappings.ts';

const __filename = fileURLToPath(import.meta.url);
const __dirname = dirname(__filename);

export interface SourcePreset {
  preset: string;
  tenses: string[];
  verbs?: string[];
}

export interface OutputPreset {
  id: string;
  name: string;
  tenses: string[];
  verbs: string[] | null;
  persons: string[] | null;
}

function nameToId(name: string): string {
  return name
    .toLowerCase()
    .replace(/\s+-\s+/g, '-')
    .replace(/\s+/g, '-');
}

export function transformPresets(source: SourcePreset[]): OutputPreset[] {
  return source.map(preset => {
    const tenses = preset.tenses.map(displayName => {
      const id = displayNameToId(displayName);
      if (!id) {
        throw new Error(`Unknown tense: ${displayName}`);
      }
      return id;
    });

    return {
      id: nameToId(preset.preset),
      name: preset.preset,
      tenses,
      verbs: preset.verbs ?? null,
      persons: null
    };
  });
}

export async function loadAndTransformPresets(): Promise<OutputPreset[]> {
  const sourcePath = join(__dirname, '../Data/sources/cefr_presets.json');
  const content = await readFile(sourcePath, 'utf-8');
  const source: SourcePreset[] = JSON.parse(content);
  return transformPresets(source);
}

// Run if executed directly
if (import.meta.url === `file://${process.argv[1]}`) {
  loadAndTransformPresets()
    .then(presets => {
      console.log('Transformed presets:');
      console.log(JSON.stringify(presets, null, 2));
    })
    .catch(console.error);
}
```

**Step 4: Run test to verify it passes**

Run: `cd scripts && node --test tests/transform-presets.test.ts`
Expected: PASS

**Step 5: Commit**

```bash
git add scripts/transform-presets.ts scripts/tests/transform-presets.test.ts
git commit -m "feat(pipeline): add preset transformation script"
```

---

## Task 4: Update assemble-app-data.ts to Include Presets

**Files:**
- Modify: `scripts/assemble-app-data.ts`

**Step 1: Add preset types to AppDataV2 interface**

Add after existing interfaces in `assemble-app-data.ts`:

```typescript
interface Preset {
  id: string;
  name: string;
  tenses: string[];
  verbs: string[] | null;
  persons: string[] | null;
}
```

Update `AppDataV2` interface:

```typescript
interface AppDataV2 {
  version: string;
  metadata: Metadata;
  presets: Preset[];  // Add this line
  lemmas: Lemma[];
  forms: Form[];
  sentences: Sentence[];
  index: Index;
}
```

**Step 2: Import and load presets**

Add import at top:

```typescript
import { loadAndTransformPresets } from './transform-presets.ts';
```

**Step 3: Update assembleAppData function**

Add preset loading after lemma loading:

```typescript
// Load presets
console.log('\n📋 Loading presets...');
const presets = await loadAndTransformPresets();
console.log(`   Found ${presets.length} presets`);
```

Update metadata:

```typescript
metadata: {
  generated: new Date().toISOString(),
  verbCount: lemmas.length,
  formCount: forms.length,
  sentenceCount: sentences.length,
  presetCount: presets.length  // Add this
}
```

Add presets to appData:

```typescript
const appData: AppDataV2 = {
  version: '2.0',
  metadata: { ... },
  presets,  // Add this line
  lemmas,
  forms,
  sentences,
  index
};
```

**Step 4: Run pipeline to verify**

Run: `cd scripts && node assemble-app-data.ts`
Expected: Output includes presets array

**Step 5: Verify app-data.json contains presets**

Run: `head -50 Data/app-data.json`
Expected: See `"presets": [...]` in output

**Step 6: Commit**

```bash
git add scripts/assemble-app-data.ts
git commit -m "feat(pipeline): include presets in app-data.json"
```

---

## Task 5: Add New Tenses to Swift Tense Enum

**Files:**
- Modify: `Sources/ViaVeredaCore/Models/Tense.swift`
- Test: `Tests/ViaVeredaCoreTests/Models/TenseTests.swift`

**Step 1: Write failing test for new tenses**

Add to `TenseTests.swift`:

```swift
@Test("Tense enum includes all continuous tenses")
func includesContinuousTenses() {
    let continuousTenses: [Tense] = [
        .presenteContinuo,
        .passadoContinuo,
        .futuroContinuo,
        .presenteContinuoDoSubjuntivo,
        .passadoContinuoDoSubjuntivo,
        .futuroContinuoDoSubjuntivo
    ]

    for tense in continuousTenses {
        #expect(Tense.allCases.contains(tense))
    }
}

@Test("Tense enum includes all compound subjunctive tenses")
func includesCompoundSubjunctiveTenses() {
    let subjunctiveTenses: [Tense] = [
        .preteritoPerfeitoDoSubjuntivo,
        .preteritoMaisQuePerfeitoDoSubjuntivo,
        .futuroCompostoDoSubjuntivo
    ]

    for tense in subjunctiveTenses {
        #expect(Tense.allCases.contains(tense))
    }
}

@Test("Tense enum includes infinitivo pessoal tenses")
func includesInfinitivoPessoal() {
    #expect(Tense.allCases.contains(.infinitivoPessoal))
    #expect(Tense.allCases.contains(.infinitivoPessoalComposto))
}
```

**Step 2: Run test to verify it fails**

Run: `cd ViaVeredaApp && swift test --filter TenseTests`
Expected: FAIL - unknown cases

**Step 3: Add new cases to Tense enum**

Update `Sources/ViaVeredaCore/Models/Tense.swift`:

```swift
public enum Tense: String, Codable, CaseIterable, Sendable {
    // Existing simple tenses
    case presente = "presente"
    case preteritoPerfeito = "preterito-perfeito"
    case preteritoImperfeito = "preterito-imperfeito"
    case futuroDoPresente = "futuro-do-presente"
    case futuroDoPreterito = "futuro-do-preterito"
    case presenteDoSubjuntivo = "presente-do-subjuntivo"
    case preteritoImperfeitoDoSubjuntivo = "preterito-imperfeito-do-subjuntivo"
    case futuroDoSubjuntivo = "futuro-do-subjuntivo"
    case gerundioParticipio = "gerundio-participio"

    // Imperative (split)
    case imperativoAfirmativo = "imperativo-afirmativo"
    case imperativoNegativo = "imperativo-negativo"

    // Continuous tenses (new)
    case presenteContinuo = "presente-continuo"
    case passadoContinuo = "passado-continuo"
    case futuroContinuo = "futuro-continuo"
    case presenteContinuoDoSubjuntivo = "presente-continuo-do-subjuntivo"
    case passadoContinuoDoSubjuntivo = "passado-continuo-do-subjuntivo"
    case futuroContinuoDoSubjuntivo = "futuro-continuo-do-subjuntivo"

    // Existing compound tenses
    case futuroComposto = "futuro-composto"
    case preteritoPerfeitoComposto = "preterito-perfeito-composto"
    case maisQuePerfeitoComposto = "mais-que-perfeito-composto"

    // Additional compound tenses (new)
    case futuroDoPresenteComposto = "futuro-do-presente-composto"
    case futuroDoPreterítoComposto = "futuro-do-preterito-composto"
    case preteritoPerfeitoDoSubjuntivo = "preterito-perfeito-do-subjuntivo"
    case preteritoMaisQuePerfeitoDoSubjuntivo = "preterito-mais-que-perfeito-do-subjuntivo"
    case futuroCompostoDoSubjuntivo = "futuro-composto-do-subjuntivo"

    // Infinitive (new)
    case infinitivoPessoal = "infinitivo-pessoal"
    case infinitivoPessoalComposto = "infinitivo-pessoal-composto"
}
```

**Step 4: Run test to verify it passes**

Run: `cd ViaVeredaApp && swift test --filter TenseTests`
Expected: PASS

**Step 5: Commit**

```bash
git add Sources/ViaVeredaCore/Models/Tense.swift Tests/ViaVeredaCoreTests/Models/TenseTests.swift
git commit -m "feat(core): add continuous, compound, and infinitive tenses"
```

---

## Task 6: Create Preset Model in Swift

**Files:**
- Create: `Sources/ViaVeredaCore/Models/Preset.swift`
- Test: `Tests/ViaVeredaCoreTests/Models/PresetTests.swift`

**Step 1: Write failing test**

Create `Tests/ViaVeredaCoreTests/Models/PresetTests.swift`:

```swift
import Testing
import Foundation
@testable import ViaVeredaCore

@Suite("Preset Tests")
struct PresetTests {

    @Test("Preset decodes from JSON correctly")
    func decodesFromJSON() throws {
        let json = """
        {
            "id": "a1-level-1",
            "name": "A1 - level 1",
            "tenses": ["presente"],
            "verbs": ["ser", "estar"],
            "persons": null
        }
        """.data(using: .utf8)!

        let preset = try JSONDecoder().decode(Preset.self, from: json)

        #expect(preset.id == "a1-level-1")
        #expect(preset.name == "A1 - level 1")
        #expect(preset.tenses == [.presente])
        #expect(preset.verbs == ["ser", "estar"])
        #expect(preset.persons == nil)
    }

    @Test("Preset with null verbs decodes correctly")
    func decodesNullVerbs() throws {
        let json = """
        {
            "id": "b1-level-1",
            "name": "B1 - level 1",
            "tenses": ["presente", "preterito-perfeito"],
            "verbs": null,
            "persons": null
        }
        """.data(using: .utf8)!

        let preset = try JSONDecoder().decode(Preset.self, from: json)

        #expect(preset.verbs == nil)
    }

    @Test("Preset is Sendable")
    func isSendable() {
        let preset = Preset(
            id: "test",
            name: "Test",
            tenses: [.presente],
            verbs: nil,
            persons: nil
        )

        // This compiles only if Preset is Sendable
        Task {
            let _ = preset
        }
    }
}
```

**Step 2: Run test to verify it fails**

Run: `swift test --filter PresetTests`
Expected: FAIL - Preset type not found

**Step 3: Write the implementation**

Create `Sources/ViaVeredaCore/Models/Preset.swift`:

```swift
import Foundation

public struct Preset: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let name: String
    public let tenses: [Tense]
    public let verbs: [String]?
    public let persons: [Person]?

    public init(
        id: String,
        name: String,
        tenses: [Tense],
        verbs: [String]?,
        persons: [Person]?
    ) {
        self.id = id
        self.name = name
        self.tenses = tenses
        self.verbs = verbs
        self.persons = persons
    }
}
```

**Step 4: Run test to verify it passes**

Run: `swift test --filter PresetTests`
Expected: PASS

**Step 5: Commit**

```bash
git add Sources/ViaVeredaCore/Models/Preset.swift Tests/ViaVeredaCoreTests/Models/PresetTests.swift
git commit -m "feat(core): add Preset model"
```

---

## Task 7: Update CardLoader to Parse Presets

**Files:**
- Modify: `Sources/ViaVeredaCore/Data/CardLoader.swift`
- Modify: `Tests/ViaVeredaCoreTests/CardLoaderTests.swift`

**Step 1: Add Preset to AppDataV2 struct**

In `CardLoader.swift`, update the private `AppDataV2` struct:

```swift
private struct AppDataV2: Codable {
    let version: String
    let metadata: Metadata
    let presets: [PresetDTO]  // Add this
    let lemmas: [Lemma]
    let forms: [Form]
    let sentences: [Sentence]

    struct PresetDTO: Codable {
        let id: String
        let name: String
        let tenses: [String]
        let verbs: [String]?
        let persons: [String]?
    }

    // ... existing nested types
}
```

**Step 2: Add loadPresets method**

Add to `CardLoader` enum:

```swift
public static func loadPresetsFromAppData(from data: Data) throws -> [Preset] {
    let decoder = JSONDecoder()
    let appData = try decoder.decode(AppDataV2.self, from: data)

    return appData.presets.compactMap { dto -> Preset? in
        let tenses = dto.tenses.compactMap { Tense(rawValue: $0) }
        guard !tenses.isEmpty else { return nil }

        let persons = dto.persons?.compactMap { personString -> Person? in
            switch personString {
            case "1s": return .eu
            case "3s": return .voce_ele_ela
            case "1p": return .nos
            case "3p": return .voces_eles_elas
            default: return nil
            }
        }

        return Preset(
            id: dto.id,
            name: dto.name,
            tenses: tenses,
            verbs: dto.verbs,
            persons: persons
        )
    }
}
```

**Step 3: Write test**

Add to `CardLoaderTests.swift`:

```swift
@Test("loadPresetsFromAppData parses presets correctly")
func loadsPresets() throws {
    let json = """
    {
        "version": "2.0",
        "metadata": {"generated": "2024-01-01", "verbCount": 1, "formCount": 1, "sentenceCount": 1, "presetCount": 1},
        "presets": [
            {"id": "a1-level-1", "name": "A1 - level 1", "tenses": ["presente"], "verbs": ["ser"], "persons": null}
        ],
        "lemmas": [],
        "forms": [],
        "sentences": [],
        "index": {"formsByLemma": {}, "formsByCefr": {}, "sentencesByForm": {}}
    }
    """.data(using: .utf8)!

    let presets = try CardLoader.loadPresetsFromAppData(from: json)

    #expect(presets.count == 1)
    #expect(presets[0].id == "a1-level-1")
    #expect(presets[0].tenses == [.presente])
    #expect(presets[0].verbs == ["ser"])
}
```

**Step 4: Run test**

Run: `swift test --filter CardLoaderTests`
Expected: PASS

**Step 5: Commit**

```bash
git add Sources/ViaVeredaCore/Data/CardLoader.swift Tests/ViaVeredaCoreTests/CardLoaderTests.swift
git commit -m "feat(core): add preset loading to CardLoader"
```

---

## Task 8: Update UserSettings for Preset Selection

**Files:**
- Modify: `Sources/ViaVeredaCore/Data/SettingsRepository.swift`

**Step 1: Replace selectedCEFRLevels with selectedPresetId**

Update `UserSettings` struct:

```swift
public struct UserSettings: Codable, Sendable {
    public var selectedPresetId: String?
    public var cardsPerSession: Int
    public var language: AppLanguage

    public init(
        selectedPresetId: String? = nil,
        cardsPerSession: Int = 10,
        language: AppLanguage = .portuguese
    ) {
        self.selectedPresetId = selectedPresetId
        self.cardsPerSession = cardsPerSession
        self.language = language
    }
}
```

**Step 1a: Build**

```bash
swift build
```

**Step 1b: Fix Build Errors**

Fix build errors and rerun Step 1a until build errors are gone.

**Step 2: Commit**

```bash
git add Sources/ViaVeredaCore/Data/SettingsRepository.swift
git commit -m "feat(core): update UserSettings for preset selection"
```

---

## Task 9: Update CardSelectorService for Preset Filtering

**Files:**
- Modify: `Sources/ViaVeredaCore/Services/CardSelectorService.swift`
- Modify: `Tests/ViaVeredaCoreTests/Services/CardSelectorTests.swift`

**Step 1: Write failing tests for preset filtering**

Add to `CardSelectorTests.swift`:

```swift
func makeTestCardWithTense(
    id: String,
    tense: Tense,
    verbId: String = "test"
) -> ConjugationCard {
    let conjugations: [Person: String] = [
        .eu: "falo", .voce_ele_ela: "fala",
        .nos: "falamos", .voces_eles_elas: "falam"
    ]
    return ConjugationCard(
        id: id, verbId: verbId, infinitive: verbId,
        tense: tense, cefrLevel: .a1, isIrregular: false,
        isReflexive: false, sentenceTemplate: "____.",
        conjugations: conjugations
    )
}

@Test("selectCardsForSession filters by preset tenses")
func filtersByPresetTenses() {
    let selector = DefaultCardSelector()

    let cards = [
        makeTestCardWithTense(id: "card1", tense: .presente, verbId: "falar"),
        makeTestCardWithTense(id: "card2", tense: .preteritoPerfeito, verbId: "falar"),
        makeTestCardWithTense(id: "card3", tense: .futuroDoPresente, verbId: "falar"),
    ]

    let preset = Preset(
        id: "test",
        name: "Test",
        tenses: [.presente, .preteritoPerfeito],
        verbs: nil,
        persons: nil
    )

    let settings = UserSettings(selectedPresetId: "test")

    let selected = selector.selectCardsForSession(
        allCards: cards,
        practiceRecords: [:],
        settings: settings,
        preset: preset,
        maxCards: 10
    )

    #expect(selected.count == 2)
    #expect(selected.allSatisfy { $0.tense == .presente || $0.tense == .preteritoPerfeito })
}

@Test("selectCardsForSession filters by preset verbs when specified")
func filtersByPresetVerbs() {
    let selector = DefaultCardSelector()

    let cards = [
        makeTestCardWithTense(id: "card1", tense: .presente, verbId: "ser"),
        makeTestCardWithTense(id: "card2", tense: .presente, verbId: "estar"),
        makeTestCardWithTense(id: "card3", tense: .presente, verbId: "falar"),
    ]

    let preset = Preset(
        id: "test",
        name: "Test",
        tenses: [.presente],
        verbs: ["ser", "estar"],
        persons: nil
    )

    let settings = UserSettings(selectedPresetId: "test")

    let selected = selector.selectCardsForSession(
        allCards: cards,
        practiceRecords: [:],
        settings: settings,
        preset: preset,
        maxCards: 10
    )

    #expect(selected.count == 2)
    #expect(selected.allSatisfy { $0.verbId == "ser" || $0.verbId == "estar" })
}

@Test("selectCardsForSession returns all cards when no preset")
func returnsAllCardsWhenNoPreset() {
    let selector = DefaultCardSelector()

    let cards = [
        makeTestCardWithTense(id: "card1", tense: .presente, verbId: "ser"),
        makeTestCardWithTense(id: "card2", tense: .preteritoPerfeito, verbId: "estar"),
    ]

    let settings = UserSettings(selectedPresetId: nil)

    let selected = selector.selectCardsForSession(
        allCards: cards,
        practiceRecords: [:],
        settings: settings,
        preset: nil,
        maxCards: 10
    )

    #expect(selected.count == 2)
}
```

**Step 2: Run test to verify it fails**

Run: `swift test --filter CardSelectorTests`
Expected: FAIL - method signature doesn't match

**Step 3: Update CardSelector protocol and implementation**

Update `CardSelectorService.swift`:

```swift
public protocol CardSelector: Sendable {
    func selectCardsForSession(
        allCards: [ConjugationCard],
        practiceRecords: [String: PracticeRecord],
        settings: UserSettings,
        preset: Preset?,
        maxCards: Int
    ) -> [ConjugationCard]
}

public struct DefaultCardSelector: CardSelector, Sendable {
    public init() {}

    public func selectCardsForSession(
        allCards: [ConjugationCard],
        practiceRecords: [String: PracticeRecord],
        settings: UserSettings,
        preset: Preset?,
        maxCards: Int
    ) -> [ConjugationCard] {
        // 1. Filter by preset (if provided)
        var eligible = allCards

        if let preset = preset {
            // Filter by tenses
            eligible = eligible.filter { preset.tenses.contains($0.tense) }

            // Filter by verbs (if specified)
            if let verbs = preset.verbs {
                eligible = eligible.filter { verbs.contains($0.verbId) }
            }
        }

        // 2. Split into due cards and new cards
        var dueCards: [ConjugationCard] = []
        var newCards: [ConjugationCard] = []

        for card in eligible {
            if let record = practiceRecords[card.id] {
                if record.isDue {
                    dueCards.append(card)
                }
            } else {
                newCards.append(card)
            }
        }

        // 3. Sort due cards by oldest first
        dueCards.sort { card1, card2 in
            let date1 = practiceRecords[card1.id]?.nextDueDate ?? Date()
            let date2 = practiceRecords[card2.id]?.nextDueDate ?? Date()
            return date1 < date2
        }

        // 4. Take up to maxCards due cards
        var session = Array(dueCards.prefix(maxCards))

        // 5. Fill remaining slots with shuffled new cards
        let remainingSlots = maxCards - session.count
        if remainingSlots > 0 {
            let shuffledNewCards = newCards.shuffled()
            session.append(contentsOf: shuffledNewCards.prefix(remainingSlots))
        }

        return session
    }
}
```

**Step 4: Update existing tests to use new signature**

Update all existing tests in `CardSelectorTests.swift` to include `preset: nil` parameter.

**Step 5: Run tests**

Run: `swift test --filter CardSelectorTests`
Expected: PASS

**Step 6: Commit**

```bash
git add Sources/ViaVeredaCore/Services/CardSelectorService.swift Tests/ViaVeredaCoreTests/Services/CardSelectorTests.swift
git commit -m "feat(core): add preset filtering to CardSelectorService"
```

---

## Task 10: Create KnowledgeScoreCalculator

**Files:**
- Create: `Sources/ViaVeredaCore/Services/KnowledgeScoreCalculator.swift`
- Test: `Tests/ViaVeredaCoreTests/Services/KnowledgeScoreCalculatorTests.swift`

**Step 1: Write failing tests**

Create `Tests/ViaVeredaCoreTests/Services/KnowledgeScoreCalculatorTests.swift`:

```swift
import Testing
import Foundation
@testable import ViaVeredaCore

@Suite("KnowledgeScoreCalculator Tests")
struct KnowledgeScoreCalculatorTests {

    func makeCard(id: String, tense: Tense, verbId: String) -> ConjugationCard {
        ConjugationCard(
            id: id, verbId: verbId, infinitive: verbId,
            tense: tense, cefrLevel: .a1, isIrregular: false,
            isReflexive: false, sentenceTemplate: "____.",
            conjugations: [.eu: "x", .voce_ele_ela: "x", .nos: "x", .voces_eles_elas: "x"]
        )
    }

    func makeRecord(cardId: String, interval: Int) -> PracticeRecord {
        var record = PracticeRecord(cardId: cardId, cardType: .conjugation)
        record.interval = interval
        return record
    }

    @Test("Returns 0 when no cards match preset")
    func returnsZeroWhenNoMatch() {
        let calculator = KnowledgeScoreCalculator()
        let preset = Preset(id: "test", name: "Test", tenses: [.presente], verbs: nil, persons: nil)

        let score = calculator.calculate(
            for: preset,
            cards: [],
            progress: [:]
        )

        #expect(score == 0.0)
    }

    @Test("Returns 0 when no cards are mastered")
    func returnsZeroWhenNoMastery() {
        let calculator = KnowledgeScoreCalculator()
        let preset = Preset(id: "test", name: "Test", tenses: [.presente], verbs: nil, persons: nil)
        let cards = [makeCard(id: "card1", tense: .presente, verbId: "ser")]
        let progress = ["card1": makeRecord(cardId: "card1", interval: 7)] // Only 7 days

        let score = calculator.calculate(for: preset, cards: cards, progress: progress)

        #expect(score == 0.0)
    }

    @Test("Returns 1.0 when all cards are mastered")
    func returnsOneWhenAllMastered() {
        let calculator = KnowledgeScoreCalculator()
        let preset = Preset(id: "test", name: "Test", tenses: [.presente], verbs: nil, persons: nil)
        let cards = [
            makeCard(id: "card1", tense: .presente, verbId: "ser"),
            makeCard(id: "card2", tense: .presente, verbId: "estar")
        ]
        let progress = [
            "card1": makeRecord(cardId: "card1", interval: 14),
            "card2": makeRecord(cardId: "card2", interval: 21)
        ]

        let score = calculator.calculate(for: preset, cards: cards, progress: progress)

        #expect(score == 1.0)
    }

    @Test("Returns correct ratio for partial mastery")
    func returnsCorrectRatioForPartialMastery() {
        let calculator = KnowledgeScoreCalculator()
        let preset = Preset(id: "test", name: "Test", tenses: [.presente], verbs: nil, persons: nil)
        let cards = [
            makeCard(id: "card1", tense: .presente, verbId: "ser"),
            makeCard(id: "card2", tense: .presente, verbId: "estar"),
            makeCard(id: "card3", tense: .presente, verbId: "ter"),
            makeCard(id: "card4", tense: .presente, verbId: "ir")
        ]
        let progress = [
            "card1": makeRecord(cardId: "card1", interval: 14), // Mastered
            "card2": makeRecord(cardId: "card2", interval: 7),  // Not mastered
            "card3": makeRecord(cardId: "card3", interval: 30), // Mastered
            // card4 has no record
        ]

        let score = calculator.calculate(for: preset, cards: cards, progress: progress)

        #expect(score == 0.5) // 2 mastered out of 4
    }

    @Test("Filters cards by preset verbs")
    func filtersCardsByPresetVerbs() {
        let calculator = KnowledgeScoreCalculator()
        let preset = Preset(id: "test", name: "Test", tenses: [.presente], verbs: ["ser", "estar"], persons: nil)
        let cards = [
            makeCard(id: "card1", tense: .presente, verbId: "ser"),
            makeCard(id: "card2", tense: .presente, verbId: "estar"),
            makeCard(id: "card3", tense: .presente, verbId: "ter") // Excluded by preset
        ]
        let progress = [
            "card1": makeRecord(cardId: "card1", interval: 14),
            "card2": makeRecord(cardId: "card2", interval: 14),
            "card3": makeRecord(cardId: "card3", interval: 14)
        ]

        let score = calculator.calculate(for: preset, cards: cards, progress: progress)

        #expect(score == 1.0) // Only ser and estar count, both mastered
    }
}
```

**Step 2: Run test to verify it fails**

Run: `swift test --filter KnowledgeScoreCalculatorTests`
Expected: FAIL - type not found

**Step 3: Write the implementation**

Create `Sources/ViaVeredaCore/Services/KnowledgeScoreCalculator.swift`:

```swift
import Foundation

public struct KnowledgeScoreCalculator: Sendable {
    public static let masteryThresholdDays = 14

    public init() {}

    public func calculate(
        for preset: Preset,
        cards: [ConjugationCard],
        progress: [String: PracticeRecord]
    ) -> Double {
        // Filter cards matching preset
        var matchingCards = cards.filter { preset.tenses.contains($0.tense) }

        if let verbs = preset.verbs {
            matchingCards = matchingCards.filter { verbs.contains($0.verbId) }
        }

        guard !matchingCards.isEmpty else { return 0.0 }

        // Count mastered cards (interval >= 14 days)
        let masteredCount = matchingCards.filter { card in
            guard let record = progress[card.id] else { return false }
            return record.interval >= Self.masteryThresholdDays
        }.count

        return Double(masteredCount) / Double(matchingCards.count)
    }
}
```

**Step 4: Run test**

Run: `swift test --filter KnowledgeScoreCalculatorTests`
Expected: PASS

**Step 5: Commit**

```bash
git add Sources/ViaVeredaCore/Services/KnowledgeScoreCalculator.swift Tests/ViaVeredaCoreTests/Services/KnowledgeScoreCalculatorTests.swift
git commit -m "feat(core): add KnowledgeScoreCalculator"
```

---

## Task 11: Create TenseTagsView Component

**Files:**
- Create: `ViaVereda/Features/Settings/TenseTagsView.swift`

**Step 1: Create the view**

```swift
import SwiftUI
import ViaVeredaCore

struct TenseTagsView: View {
    let tenses: [Tense]

    var body: some View {
        FlowLayout(spacing: 8) {
            ForEach(tenses, id: \.self) { tense in
                Text(tense.displayName)
                    .font(.caption)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(colorForTense(tense))
                    .foregroundStyle(.white)
                    .clipShape(Capsule())
            }
        }
    }

    private func colorForTense(_ tense: Tense) -> Color {
        switch tense {
        // Indicative - greens
        case .presente, .preteritoPerfeito, .preteritoImperfeito:
            return .green
        case .futuroDoPresente, .futuroDoPreterito:
            return Color(red: 0.2, green: 0.6, blue: 0.2)

        // Subjunctive - purples
        case .presenteDoSubjuntivo, .preteritoImperfeitoDoSubjuntivo, .futuroDoSubjuntivo:
            return .purple
        case .preteritoPerfeitoDoSubjuntivo, .preteritoMaisQuePerfeitoDoSubjuntivo, .futuroCompostoDoSubjuntivo:
            return Color(red: 0.6, green: 0.3, blue: 0.7)

        // Imperative - orange
        case .imperativoAfirmativo, .imperativoNegativo:
            return .orange

        // Continuous - teal
        case .presenteContinuo, .passadoContinuo, .futuroContinuo:
            return .teal
        case .presenteContinuoDoSubjuntivo, .passadoContinuoDoSubjuntivo, .futuroContinuoDoSubjuntivo:
            return Color(red: 0.2, green: 0.5, blue: 0.5)

        // Compound - blue
        case .preteritoPerfeitoComposto, .maisQuePerfeitoComposto, .futuroComposto:
            return .blue
        case .futuroDoPresenteComposto, .futuroDoPreterítoComposto:
            return Color(red: 0.3, green: 0.4, blue: 0.7)

        // Infinitive - gray
        case .infinitivoPessoal, .infinitivoPessoalComposto:
            return .gray

        default:
            return .secondary
        }
    }
}

// Simple FlowLayout for horizontal wrapping
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let result = arrange(proposal: proposal, subviews: subviews)
        return result.size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = arrange(proposal: proposal, subviews: subviews)
        for (index, position) in result.positions.enumerated() {
            subviews[index].place(at: CGPoint(x: bounds.minX + position.x, y: bounds.minY + position.y), proposal: .unspecified)
        }
    }

    private func arrange(proposal: ProposedViewSize, subviews: Subviews) -> (size: CGSize, positions: [CGPoint]) {
        let maxWidth = proposal.width ?? .infinity
        var positions: [CGPoint] = []
        var currentX: CGFloat = 0
        var currentY: CGFloat = 0
        var lineHeight: CGFloat = 0
        var maxX: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)

            if currentX + size.width > maxWidth && currentX > 0 {
                currentX = 0
                currentY += lineHeight + spacing
                lineHeight = 0
            }

            positions.append(CGPoint(x: currentX, y: currentY))
            lineHeight = max(lineHeight, size.height)
            currentX += size.width + spacing
            maxX = max(maxX, currentX)
        }

        return (CGSize(width: maxX, height: currentY + lineHeight), positions)
    }
}
```

**Step 2: Add displayName extension to Tense**

Add to `Tense.swift`:

```swift
extension Tense {
    public var displayName: String {
        switch self {
        case .presente: return "Presente"
        case .preteritoPerfeito: return "Pretérito Perfeito"
        case .preteritoImperfeito: return "Pretérito Imperfeito"
        case .futuroDoPresente: return "Futuro do Presente"
        case .futuroDoPreterito: return "Futuro do Pretérito"
        case .presenteDoSubjuntivo: return "Presente do Subjuntivo"
        case .preteritoImperfeitoDoSubjuntivo: return "Pretérito Imperfeito do Subjuntivo"
        case .futuroDoSubjuntivo: return "Futuro do Subjuntivo"
        case .imperativoAfirmativo: return "Imperativo Afirmativo"
        case .imperativoNegativo: return "Imperativo Negativo"
        case .presenteContinuo: return "Presente Contínuo"
        case .passadoContinuo: return "Passado Contínuo"
        case .futuroContinuo: return "Futuro Contínuo"
        case .presenteContinuoDoSubjuntivo: return "Presente Contínuo do Subjuntivo"
        case .passadoContinuoDoSubjuntivo: return "Passado Contínuo do Subjuntivo"
        case .futuroContinuoDoSubjuntivo: return "Futuro Contínuo do Subjuntivo"
        case .preteritoPerfeitoComposto: return "Pretérito Perfeito Composto"
        case .maisQuePerfeitoComposto: return "Pretérito Mais-que-perfeito Composto"
        case .futuroComposto: return "Futuro Composto"
        case .futuroDoPresenteComposto: return "Futuro do Presente Composto"
        case .futuroDoPreterítoComposto: return "Futuro do Pretérito Composto"
        case .preteritoPerfeitoDoSubjuntivo: return "Pretérito Perfeito do Subjuntivo"
        case .preteritoMaisQuePerfeitoDoSubjuntivo: return "Pretérito Mais-que-perfeito do Subjuntivo"
        case .futuroCompostoDoSubjuntivo: return "Futuro Composto do Subjuntivo"
        case .infinitivoPessoal: return "Infinitivo Pessoal"
        case .infinitivoPessoalComposto: return "Infinitivo Pessoal Composto"
        case .gerundioParticipio: return "Gerúndio/Particípio"
        }
    }
}
```

**Step 3: Commit**

```bash
git add ViaVereda/Features/Settings/TenseTagsView.swift Sources/ViaVeredaCore/Models/Tense.swift
git commit -m "feat(ui): add TenseTagsView component with colored capsules"
```

---

## Task 12: Create KnowledgeScoreView Component

**Files:**
- Create: `ViaVereda/Features/Settings/KnowledgeScoreView.swift`

**Step 1: Create the view**

```swift
import SwiftUI

struct KnowledgeScoreView: View {
    let score: Double // 0.0 to 1.0

    var body: some View {
        HStack {
            Text("Knowledge score:")

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    // Background
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.gray.opacity(0.3))

                    // Progress
                    RoundedRectangle(cornerRadius: 4)
                        .fill(progressColor)
                        .frame(width: geometry.size.width * score)
                }
            }
            .frame(height: 12)

            Text(percentageText)
                .font(.subheadline)
                .monospacedDigit()
        }
    }

    private var percentageText: String {
        String(format: "%.1f%%", score * 100)
    }

    private var progressColor: Color {
        switch score {
        case 0..<0.33: return .red
        case 0.33..<0.66: return .yellow
        default: return .green
        }
    }
}

#Preview {
    VStack(spacing: 20) {
        KnowledgeScoreView(score: 0.0)
        KnowledgeScoreView(score: 0.25)
        KnowledgeScoreView(score: 0.5)
        KnowledgeScoreView(score: 0.75)
        KnowledgeScoreView(score: 1.0)
    }
    .padding()
}
```

**Step 2: Commit**

```bash
git add ViaVereda/Features/Settings/KnowledgeScoreView.swift
git commit -m "feat(ui): add KnowledgeScoreView component"
```

---

## Task 13: Create PresetPickerView

**Files:**
- Create: `ViaVereda/Features/Settings/PresetPickerView.swift`

**Step 1: Create the view**

```swift
import SwiftUI
import ViaVeredaCore

struct PresetPickerView: View {
    let presets: [Preset]
    @Binding var selectedPresetId: String?
    let knowledgeScore: Double

    var selectedPreset: Preset? {
        presets.first { $0.id == selectedPresetId }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Preset picker
            Picker("Default presets:", selection: $selectedPresetId) {
                Text("-----").tag(nil as String?)
                ForEach(presets) { preset in
                    Text(preset.name).tag(preset.id as String?)
                }
            }
            .pickerStyle(.menu)

            // Preset details
            if let preset = selectedPreset {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Preset details:")
                        .font(.headline)

                    // Tenses
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Tenses:")
                            .font(.subheadline)
                        TenseTagsView(tenses: preset.tenses)
                    }

                    // Persons
                    HStack {
                        Text("Persons:")
                            .font(.subheadline)
                        Text("eu, ele, nós, eles")
                            .foregroundStyle(.secondary)
                    }

                    // Knowledge score
                    KnowledgeScoreView(score: knowledgeScore)
                }
                .padding()
                .background(Color(.systemGray6))
                .cornerRadius(12)
            }
        }
    }
}

#Preview {
    PresetPickerView(
        presets: [
            Preset(id: "a1-1", name: "A1 - level 1", tenses: [.presente], verbs: ["ser"], persons: nil),
            Preset(id: "a1-2", name: "A1 - level 2", tenses: [.presente, .preteritoPerfeito], verbs: nil, persons: nil)
        ],
        selectedPresetId: .constant("a1-1"),
        knowledgeScore: 0.324
    )
    .padding()
}
```

**Step 2: Commit**

```bash
git add ViaVereda/Features/Settings/PresetPickerView.swift
git commit -m "feat(ui): add PresetPickerView component"
```

---

## Task 14: Update SettingsView to Use Presets

**Files:**
- Modify: `ViaVereda/Features/Settings/SettingsView.swift`
- Modify: `ViaVereda/Features/Settings/SettingsViewModel.swift`

**Step 1: Update SettingsViewModel**

Find and update `SettingsViewModel` to include:
- `presets: [Preset]`
- `selectedPresetId: String?`
- `knowledgeScore: Double`

**Step 2: Update SettingsView**

Replace the CEFR Level selection section with PresetPickerView:

```swift
// Presets section (replaces CEFR Level selection)
Section {
    if let vm = viewModel {
        PresetPickerView(
            presets: vm.presets,
            selectedPresetId: Binding(
                get: { vm.selectedPresetId },
                set: { vm.updateSelectedPreset($0) }
            ),
            knowledgeScore: vm.knowledgeScore
        )
    }
} header: {
    Text("Presets")
}
```

Remove the old CEFR Level section entirely.

**Step 3: Build and verify**

Run: Build the app in Xcode
Expected: App compiles, settings show preset picker

**Step 4: Commit**

```bash
git add ViaVereda/Features/Settings/SettingsView.swift ViaVereda/Features/Settings/SettingsViewModel.swift
git commit -m "feat(ui): integrate preset picker into settings"
```

---

## Task 15: Update Callers of CardSelectorService

**Files:**
- Search for all usages of `selectCardsForSession` and update to pass `preset` parameter

**Step 1: Find all usages**

Run: `grep -r "selectCardsForSession" --include="*.swift"`

**Step 2: Update each caller to include preset parameter**

For each caller:
1. Get the preset from app data based on settings
2. Pass preset to `selectCardsForSession`

**Step 3: Build and test**

Run: Full build and test suite
Expected: All tests pass

**Step 4: Commit**

```bash
git add -A
git commit -m "fix: update CardSelectorService callers with preset parameter"
```

---

## Task 16: Run Full Pipeline and Verify

**Step 1: Run the full pipeline**

Run: `cd scripts && node run-pipeline.ts`
Expected: Pipeline completes successfully with presets

**Step 2: Verify app-data.json**

Run: `jq '.presets | length' Data/app-data.json`
Expected: 12 (number of presets)

**Step 3: Run all Swift tests**

Run: `swift test`
Expected: All tests pass

**Step 4: Build and run app in simulator**

Run: Build in Xcode, launch on simulator
Expected: App launches, settings show preset picker, selecting preset filters cards

**Step 5: Final commit**

```bash
git add -A
git commit -m "feat: complete CEFR presets implementation"
```

---

## Summary

| Task | Description | Estimated Complexity |
|------|-------------|---------------------|
| 1 | Tense display name mappings | Simple |
| 2 | Extend compound tense generation | Medium |
| 3 | Create preset transformation script | Simple |
| 4 | Update assemble-app-data.ts | Simple |
| 5 | Add new tenses to Swift enum | Simple |
| 6 | Create Preset model | Simple |
| 7 | Update CardLoader for presets | Simple |
| 8 | Update UserSettings | Simple |
| 9 | Update CardSelectorService | Medium |
| 10 | Create KnowledgeScoreCalculator | Simple |
| 11 | Create TenseTagsView | Medium |
| 12 | Create KnowledgeScoreView | Simple |
| 13 | Create PresetPickerView | Simple |
| 14 | Update SettingsView | Medium |
| 15 | Update CardSelectorService callers | Simple |
| 16 | Full pipeline verification | Simple |
