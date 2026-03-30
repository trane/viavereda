# CEFR Presets Feature Design

## Overview

Add a preset system that lets users select predefined CEFR-based configurations (A1-1 through B2-3) to control which tenses and verbs appear in practice sessions. Each preset shows a knowledge score based on spaced repetition mastery.

## Decisions

| Decision | Choice |
|----------|--------|
| Custom presets | Deferred to future release; CEFR presets only for now |
| Verb filtering | A1/A2 presets filter verbs; B1/B2 use all verbs |
| Knowledge score | Mastery-based: % of cards with interval >= 14 days |
| Preset selection effect | Immediate filter on next session |
| CEFR level toggles | Removed; presets replace them entirely |
| Person filtering | All 4 persons always (model supports future customization) |
| Data location | Bundled in app-data.json via pipeline |
| New tenses | Add all missing tenses; pipeline generates data |
| Migration | None; fresh install assumed |

## Data Model

### Pipeline Output (app-data.json)

```json
{
  "version": "2.0",
  "presets": [
    {
      "id": "a1-level-1",
      "name": "A1 - level 1",
      "tenses": ["presente"],
      "verbs": ["estar", "falar", "ir", "poder", "querer", "saber", "ser", "ter", "trabalhar"],
      "persons": null
    },
    {
      "id": "b1-level-1",
      "name": "B1 - level 1",
      "tenses": ["presente", "preterito-perfeito", "preterito-imperfeito", ...],
      "verbs": null,
      "persons": null
    }
  ],
  "lemmas": [...],
  "forms": [...],
  "sentences": [...],
  "index": {...}
}
```

- `tenses`: kebab-case IDs matching Swift `Tense` enum
- `verbs`: `null` = all verbs, array = filtered list (A1/A2 only)
- `persons`: `null` = all persons (reserved for future custom presets)

### Swift Models

```swift
struct Preset: Codable, Sendable, Identifiable {
    let id: String
    let name: String
    let tenses: [Tense]
    let verbs: [String]?      // nil = all verbs
    let persons: [Person]?    // nil = all persons
}

struct AppData: Codable, Sendable {
    let version: String
    let presets: [Preset]
    let lemmas: [Lemma]
    let forms: [Form]
    let sentences: [Sentence]
    let index: AppDataIndex
}

struct UserSettings: Codable, Sendable {
    var selectedPresetId: String?
    var cardsPerSession: Int
    var language: AppLanguage
}
```

## New Tenses

Add to Swift `Tense` enum and pipeline:

| Display Name | ID |
|--------------|-----|
| Presente Contínuo | presente-continuo |
| Passado Contínuo | passado-continuo |
| Presente Contínuo do Subjuntivo | presente-continuo-do-subjuntivo |
| Passado Contínuo do Subjuntivo | passado-continuo-do-subjuntivo |
| Futuro Contínuo | futuro-continuo |
| Futuro Contínuo do Subjuntivo | futuro-continuo-do-subjuntivo |
| Pretérito Perfeito do Subjuntivo | preterito-perfeito-do-subjuntivo |
| Futuro do Presente Composto | futuro-do-presente-composto |
| Futuro do Pretérito Composto | futuro-do-preterito-composto |
| Pretérito Mais-que-perfeito do Subjuntivo | preterito-mais-que-perfeito-do-subjuntivo |
| Futuro Composto do Subjuntivo | futuro-composto-do-subjuntivo |
| Infinitivo Pessoal | infinitivo-pessoal |
| Infinitivo Pessoal Composto | infinitivo-pessoal-composto |

Pipeline extends `generate-compounds.ts` to create continuous tenses and additional compound forms.

## Card Filtering

### CardSelectorService

```swift
func selectCardsForSession(
    from cards: [ConjugationCard],
    preset: Preset?,
    progressRecords: [String: CardProgress],
    count: Int
) -> [ConjugationCard]
```

Filtering cascade:
1. **Tense filter** - `card.tense` must be in `preset.tenses`
2. **Verb filter** - If `preset.verbs != nil`, `card.verbId` must be in list
3. **Due/new selection** - Existing spaced repetition logic

### Knowledge Score

```swift
func knowledgeScore(
    for preset: Preset,
    cards: [ConjugationCard],
    progress: [String: CardProgress]
) -> Double  // 0.0 to 1.0
```

Logic:
1. Filter cards matching preset's tenses/verbs
2. Count cards where `progress.interval >= 14 days`
3. Return `masteredCount / totalMatchingCards`

## Settings UI

```
┌─────────────────────────────────────────┐
│ Presets                                 │
├─────────────────────────────────────────┤
│ Default presets:  [A1 - level 1 ▼]      │
├─────────────────────────────────────────┤
│ Preset details:                         │
│                                         │
│ Tenses:                                 │
│ ┌──────────┐ ┌─────────────────┐        │
│ │ Presente │ │ Pretérito Perf. │ ...    │
│ └──────────┘ └─────────────────┘        │
│                                         │
│ Persons: eu, ele, nós, eles             │
│                                         │
│ Knowledge score:                        │
│ [████████░░░░░░░░░░░░] 32.4%            │
└─────────────────────────────────────────┘
```

Components:
- **Picker**: Native SwiftUI `Picker` with preset names
- **Tense tags**: `FlowLayout` with colored capsules by tense category
- **Persons**: Static text "eu, ele, nós, eles"
- **Progress bar**: `ProgressView` showing knowledge score

Tense tag colors by category:
- Indicative: green shades
- Subjunctive: purple/pink shades
- Imperative: orange
- Compound: blue shades

## Implementation Phases

### Phase 1: Pipeline

1. Create `scripts/data/tense-mappings.json` - display names ↔ IDs
2. Extend `generate-compounds.ts` - continuous and additional compound tenses
3. Create `transform-presets.ts` - normalize and validate preset data
4. Update `assemble-app-data.ts` - include `presets[]` in output
5. Add new tenses to `Data/sources/tenses/` with CEFR levels

### Phase 2: Swift Models

1. Add 13 new cases to `Tense` enum
2. Create `Preset` struct
3. Add `presets: [Preset]` to `AppData` struct
4. Update `CardLoader` to parse presets

### Phase 3: Business Logic

1. Update `UserSettings` with `selectedPresetId`
2. Update `CardSelectorService` to filter by preset
3. Create `KnowledgeScoreCalculator`

### Phase 4: UI

1. Create `PresetPickerView`
2. Create `TenseTagsView` (colored capsules)
3. Create `KnowledgeScoreView` (progress bar)
4. Update `SettingsView` - integrate preset section, remove CEFR toggles

## Future: Custom Presets

When adding custom presets:
- Add `UserPreset` struct stored in SwiftData
- Include `persons: [Person]` for person filtering
- Add "Your presets" picker above "Default presets"
- Add "Customize" button to create/edit user presets
