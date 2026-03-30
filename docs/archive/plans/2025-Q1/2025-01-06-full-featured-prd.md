# Via Vereda: Full-Featured App PRD

**Status:** Approved
**Created:** 2025-01-06
**Last Updated:** 2025-01-07
**Interview Completed:** 2025-01-07

---

## Vision

Via Vereda helps you master Brazilian Portuguese verbs through spaced repetition. The alpha focuses on mechanics; the full-featured app transforms rote practice into **contextual, immersive learning** with rich sentence context and deep grammatical insight.

### North Stars

1. **Progress Visibility** — Always know where you are in your learning journey. Not just "cards due today" but: which tenses are you mastering? Which verbs are weak? How has your practice trended over time?

2. **Pedagogical Depth** — Every card is an opportunity to learn more than just conjugation. Scene-setting context, tense explanations, and layered translations transform practice into understanding.

### What This Is NOT

- A gamified streak-chaser (no streak anxiety; reframed as "practice history")
- A social/competitive app
- A general Portuguese course (verbs only, deliberately focused)
- A scenario-based card organizer (deferred to future version)

---

## Architecture

### Current Structure (Already Implemented)

```
Sources/ViaVeredaCore/        ← Swift Package
├── Models/                   → Pure data types (Verb, Card, Tense, etc.)
├── Data/                     → Repositories + SwiftData entities
├── CardEngine/               → Card selection & presentation
├── Services/                 → Business logic (SM2, SessionCoordinator, etc.)
└── SpacedRep/                → SM-2 algorithm

ViaVereda/                    ← iOS App
├── Features/
│   ├── Home/                 → HomeView + HomeViewModel
│   ├── Practice/             → Session views + PracticeSessionViewModel
│   ├── Settings/             → SettingsView + SettingsViewModel
│   └── Stats/                → StatsView + StatsViewModel
├── Design/                   → Theme, colors, components
└── DependencyInjection/      → AppDependencies container
```

### Phase 1 Target Structure

```
Sources/ViaVeredaCore/
├── Models/                   → Pure data types
├── Repositories/             → Renamed from Data/ (protocols + implementations)
├── CardEngine/               → Card selection & presentation
├── Services/                 → Business logic
└── SpacedRep/                → SM-2 algorithm

ViaVereda/
├── Features/
│   ├── Home/
│   ├── Practice/
│   ├── Settings/
│   └── Stats/
├── Design/
├── DependencyInjection/
└── Navigation/               → Path-based routing (new)
```

### Key Principles

- **Views are dumb** — Zero business logic, only bind to ViewModel
- **ViewModels are testable** — All logic lives here, injected dependencies
- **Repositories hide persistence** — SwiftData details don't leak
- **Protocols at boundaries** — Every dependency is injectable/mockable
- **Actor-isolated repositories** — SwiftData access via @ModelActor (already implemented)

### Platform Requirements

- **iOS 26 minimum** — Required for Liquid Glass design language
- **Xcode 18**
- **Localization:** English and Brazilian Portuguese UI; content in Portuguese

### Swift 6 Concurrency (First-Class)

This is a **modern Swift 6 app** with strict concurrency checking enabled.

**ViewModels:**
- Annotated with `@MainActor` (UI state must be main-thread)
- Use `@Observable` macro for reactive state
- Async methods for data loading

**Repositories:**
- Use `@ModelActor` for SwiftData isolation (current pattern)
- All access is async

**Dependency Injection:**
- SwiftUI `@Environment` for view-level injection
- Explicit init injection for ViewModels

**Navigation:**
- `NavigationStack` with path-based routing
- Internal state-based navigation (URL schemes deferred)

**Patterns to avoid:**
- `nonisolated(unsafe)` as an escape hatch
- Excessive `@unchecked Sendable` conformances
- Blocking main thread with synchronous data access

---

## Autonomous AI Work Guardrails

### Hard Stops (Agent MUST ask before proceeding)

1. **Test suite won't compile after 2 attempts** — Stop, describe error, await guidance
2. **Same MCP/CLI command fails twice** — Stop, don't retry, describe what was tried
3. **Uncertainty about desired behavior** — If a test could go either way, ask
4. **Xcode project file changes** — `.xcodeproj`/`.xcworkspace` modifications need review

### Xcode Command Journal

File: `docs/xcode-journal.jsonl` (JSON Lines format, append-only)

```json
{"timestamp":"2025-01-06T10:23:00Z","command":"xcodebuild test -scheme ViaVeredaApp -destination 'platform=iOS Simulator,name=iPhone 15'","success":false,"error":"Simulator 'iPhone 15' not found","context":{"available_simulators":["iPhone 15 Pro","iPhone SE"]}}
{"timestamp":"2025-01-06T10:24:00Z","command":"xcodebuild test -scheme ViaVeredaApp -destination 'platform=iOS Simulator,name=iPhone 15 Pro'","success":true,"duration_seconds":45,"tests_passed":34,"tests_failed":0}
```

**Rules:**
- Never edit existing entries
- Append new entries only
- Log both failures AND successes
- **Auto-apply simple fixes** (e.g., simulator name corrections) to CLAUDE.md
- **Propose complex changes** for human review

### Token Efficiency

The `data/` directory contains large JSON files (~7MB+). Agents should **never** read these during normal work.

**Instead:**
- `docs/data-summary.md` — Distilled facts about the data
- `scripts/CLAUDE.md` — Pipeline-specific context
- Agent reads JSON **only** when explicitly changing the data pipeline

### Test Approval

- **PR review required** for all test changes
- **Full ViewInspector migration** — Port XCUITest scenarios to ViewInspector, then delete XCUITests

---

## App Navigation

### Tab Bar Structure (3 Tabs + Contextual Access)

| Tab | Purpose |
|-----|---------|
| Home | Cards due count, quick stats preview, start practice |
| Practice | Active practice session |
| Settings | Batch size, preset selection, preferences |

**Contextual Access (not tabs):**
- **Stats** — Accessible from Home (sheet or navigation)
- **Tense Reference** — Accessible from Practice result view (modal) and Settings

---

## Feature: Sessions & Card Selection

### Session Configuration

| Setting | Value |
|---------|-------|
| Default batch size | 10 cards |
| Configurable options | 5 / 10 / 15 / 20 (in Settings) |
| Session persistence | Auto-save on background |

### Answer Matching

- **Exact match required** including accents
- `caíu` is wrong if correct answer is `caiu`
- Enforces proper Portuguese orthography
- **No special feedback for accent errors** — wrong is wrong; correct answer shown with proper accents

### SM2 & Card Selection Algorithm

#### Normal Practice Flow

1. Respect SM2 timing — only show cards that are due
2. When filtering by preset, still respect SM2 timing
3. Due cards sorted by `nextDueDate` (oldest first)
4. Fill remaining slots with shuffled new cards

#### Session Re-queue (Mastery Loop)

- Missed cards reappear later in the same session
- Must get card correct to complete session
- Scene-setting is part of the sentence — naturally preserved on re-queue

### Extra Practice (Zero Cards Due)

When all cards are completed:
- Home shows "All done!" with Extra Practice option
- Card selection: **From current preset only** (not random across all cards)

---

## Feature: Card Enrichment

### Enriched Card Structure

```swift
struct EnrichedSentence {
    // Existing (from current sentence data)
    let id: String
    let template: String                    // "Ele _____ no parque."
    let blanks: [BlankInfo]
    let verbId: String
    let tense: Tense
    let vocabLevel: CEFRLevel

    // New Enrichments (per sentence, not per scenario)
    let sceneSetting: String                // Portuguese scene context
    let tenseHintContextual: String         // Why this tense here?
    let translationNatural: String          // "He fell in the park."
    let translationLiteral: String          // "ele = he, caiu = fell (cair), no = in the, parque = park"

    // Quality Control
    var reportedIssue: CardIssueReport?     // User-reported problems
}

struct CardIssueReport: Codable {
    let reportedAt: Date
    let comment: String?                    // Optional user explanation
}
```

### Content Generation

- **~4,500 sentence enrichments** via local LLM (Ollama/llama.cpp)
- Scene-settings are **per-sentence** (baked into sentence generation, not per-scenario variants)
- Tense hints are LLM-generated (sentence-specific, not templates)
- **Quality gate:** "Report problem" flag with optional comment, stored locally for manual review

### Practice View Display

**All enrichments shown from first attempt** — no progressive disclosure during question phase.

```
┌─────────────────────────────────────────┐
│ "Seu filho de 3 anos corre em direção   │  ← Scene-setting (Portuguese, subtle)
│  ao escorregador. Você vê ele tropeçar  │
│  e grita..."                            │
│                                         │
│ ┌─────────────────────────────────────┐ │
│ │  Ele _______ ? (cair)               │ │
│ │                                     │ │
│ │  [          input field          ]  │ │  ← Standard text field
│ └─────────────────────────────────────┘ │
│                                         │
│  Pretérito Perfeito (i)                 │  ← Tense label visible
└─────────────────────────────────────────┘
```

### Result View Display

**Tense hint:** Always shown (correct and incorrect answers)

```
┌─────────────────────────────────────────┐
│ Correct!                                │
│                                         │
│ "Ele caiu?"                             │
│                                         │
│ Pretérito Perfeito (i)                  │  ← Tap for deep-dive modal
│ "Ação completa — ele já caiu"           │  ← Contextual hint (Portuguese)
│                                         │
│ ┌─ Translation ─────────────────────┐   │
│ │ "Did he fall?"                    │   │  ← Tap 1: Natural
│ │                                   │   │
│ │ ele = he  caiu = fell (cair)      │   │  ← Tap 2: Literal
│ └───────────────────────────────────┘   │  ← Tap 3+: Stay revealed
│                                         │
│ ⚠️ Report problem                        │  ← Flag for quality issues
│                                         │
│           [ Next Card ]                 │
└─────────────────────────────────────────┘
```

### Layered Translation Reveal

| State | Display |
|-------|---------|
| Hidden | *"Tap to see translation"* (muted) |
| Tap 1 | Natural English: *"Did he fall?"* |
| Tap 2 | Literal breakdown: *"ele = he, caiu = fell (from cair)"* |
| Tap 3+ | **Stay revealed** — no cycling back |

### Native Text Selection

- Standard iOS text selection behavior
- No special handling needed

---

## Feature: Tense Deep-Dive

### Access Points

1. **Practice result view** — Tap tense label to open modal
2. **Settings** — Browse all tense explanations via navigation

### Tense Modal Content

```
┌─────────────────────────────────────────┐
│ Pretérito Perfeito                    X │
├─────────────────────────────────────────┤
│ Ações completas no passado com um       │  ← Portuguese content
│ ponto final claro.                      │
│                                         │
│ Português Brasileiro:                   │
│ Usado mais que o Pretérito Imperfeito   │
│ na fala casual. Frequentemente          │
│ substitui o Presente Perfeito Composto. │
│                                         │
│ Erros comuns:                           │  ← Static curated content
│ - Confundir com Imperfeito (contínuo)   │
│ - Usar ter + particípio                 │
│                                         │
│ Seus padrões:                           │  ← Personalized from 3-layer analytics
│ - 3 erros com verbos -ir esta semana    │
│ - 40% taxa de erro em eu + pretérito    │
│                                         │
│ Exemplos:                               │
│ - Eu comi pizza ontem.                  │
│ - Ela falou com ele.                    │
│ - Nós fomos ao parque.                  │
└─────────────────────────────────────────┘
```

**Content structure:**
- Static "Common mistakes" section (curated, same for everyone)
- **"Your patterns" section** — Surfaces existing 3-layer analytics data (person/tense/ending stats)
- Shown when sufficient data exists

**Data:**
- TenseExplanation content: LLM-generated, human-reviewed
- ~10 tenses × Portuguese content = ~10 entries (Portuguese only)

---

## Feature: Practice History & Stats

**Reframing:** This is "Practice History" not "streaks" — emphasizes learning patterns over consecutive-day anxiety.

### Home Screen

- **Cards due count** as hero metric (large, prominent)
- **Quick stats preview** — streak count, mastery percentage
- "Start Practice" button
- Preset indicator (current selection)

### Stats View (Contextual Access)

| Metric | Visualization |
|--------|---------------|
| Cards completed | Daily focus (primary view) |
| Practice history | Calendar patterns (not "streak") |
| Tense mastery | Progress bars per tense |
| Weak verbs | Sorted list (**informational only** — tap-to-practice deferred) |

### Weak Verbs

**Definition:** SM2 ease factor only (lowest ease = weakest)
- Uses existing ease factor calculation
- No blended scoring with recent error rate

**Display:** Informational list showing weakest verbs
- Tap-to-practice feature **deferred** to future version

### Data Requirements

- **Per-review timestamps** — New `ReviewHistory` model to track every answer
- **Session completion tracking** — Already exists in current architecture
- Store: timestamp, cardId, correct/incorrect, person shown

### ReviewHistory Model

```swift
struct ReviewHistoryEntry: Codable, Identifiable {
    let id: UUID
    let timestamp: Date
    let cardId: String
    let personKey: String
    let wasCorrect: Bool
    let responseTimeMs: Int?              // Optional for future analysis
}
```

---

## Data Loading & Sync

### Verb Data

- **Pre-bundled** in app binary
- Compiled at build time for instant availability
- No network dependency

### iCloud Sync

- **Local only** for V1
- SwiftData architecture allows future CloudKit integration
- No sync complexity in initial implementation

---

## Implementation Phases

### Phase 0: Foundation

| Task | Deliverable | Human Required? |
|------|-------------|-----------------|
| Test triage | `docs/test-triage.md` | Review & approve |
| Initialize Xcode journal | `docs/xcode-journal.jsonl` | No |
| Create data summary | `docs/data-summary.md` | No |
| Update CLAUDE.md | Guardrails, journal, data rules | Review & approve |

**Exit:** Test triage approved, guardrails documented.

### Phase 1: Architecture Refactor

| Task | Deliverable |
|------|-------------|
| Rename Data → Repositories | Organizational clarity (no functional change) |
| Port XCUITest scenarios to ViewInspector | Migrate test coverage |
| Delete XCUITests | Remove after migration complete |
| NavigationStack routing | Path-based internal navigation |
| Verify concurrency | Zero warnings with strict checking |

**Concurrency checklist:**
- [ ] ViewModels are `@MainActor`
- [ ] Repositories use `@ModelActor` (already true)
- [ ] Protocols use `Sendable` constraints appropriately
- [ ] No `nonisolated(unsafe)` escape hatches
- [ ] Async/await for all data loading paths

**Exit:** Clean MVVM, ViewInspector tests, path-based navigation.

### Phase 2: Card Enrichment

| Task | Deliverable |
|------|-------------|
| Extend sentence model | scene-setting, tense hint, translations |
| Generate enriched content | Local LLM generates ~4,500 enrichments |
| Update pipeline | Add enrichment generation step |
| Scene-setting in practice view | Portuguese context above card |
| Contextual tense hint | Always shown after answer (Portuguese) |
| Layered translation reveal | Three-state disclosure |
| Report issue flag | Per-card quality reporting with optional comment |
| Update answer validation | Enforce accent correctness |

**Exit:** Cards show rich context; translations available.

### Phase 3: Practice History

| Task | Deliverable |
|------|-------------|
| ReviewHistory model | New SwiftData entity for per-review tracking |
| ReviewHistoryRepository | Actor-isolated storage |
| Per-review logging | Save timestamp + result for every answer |
| Home screen quick stats | Streak + mastery preview |
| Stats view | Calendar patterns, tense mastery bars |
| Weak verbs list | Informational display (no tap action) |

**Exit:** Full practice history visibility.

### Phase 4: Tense Reference

| Task | Deliverable |
|------|-------------|
| TenseExplanation model | Portuguese content per tense |
| Generate tense content | Local LLM drafts ~10 explanations |
| Human review | Curate LLM-generated explanations |
| Deep-dive modal | Tappable from practice result view |
| Tense browser | Accessible from Settings |
| Personalized patterns | Surface 3-layer analytics in modal |

**Exit:** Tap any tense → full explanation with personalized insights.

---

## Deferred Features (Future Versions)

The following features were identified during interview as requiring separate, in-depth design:

### Scenarios & Personas

**Why deferred:** Scenario-based card filtering conflicts fundamentally with SM-2 timing. Showing a non-due card because it "fits the scenario" while a genuinely due card goes unpracticed breaks spaced repetition's core principle.

**Future approach:** Design scenarios as a separate practice mode that coexists with SM-2 practice, rather than filtering within it.

### Tap-to-Practice Weak Verbs

**Why deferred:** Bypassing SM-2 for explicit verb practice needs careful design to not undermine the algorithm.

### Deep Linking (URL Schemes)

**Why deferred:** Personal-use app doesn't need external URL schemes. Internal path-based routing is sufficient.

### Scenario Completion Tracking

**Why deferred:** Depends on scenario feature.

---

## UI Mockup Fidelity

The ASCII mockups in this document are **starting points**. Expect iteration based on how the UI feels in actual use. Information hierarchy and content are specified; visual polish will evolve.

---

## Deployment

**Target:** Personal use only (direct install to phone)
- No App Store submission
- Deploy via Xcode as updates are made
- Xcode 18 / iOS 26

---

## Localization Strategy

| Content Type | Languages |
|--------------|-----------|
| UI strings | English + Brazilian Portuguese |
| Scene-settings | Portuguese only |
| Tense hints | Portuguese only |
| Tense explanations | Portuguese only |
| Translations | English (target language for learner) |

**Rationale:** Immersive Portuguese content for learning; UI accommodates language preference.

---

## Iteration Approach

Each phase is independently deployable:
- **Phase 0-1:** Internal quality (no visible user change)
- **Phase 2:** Enriched cards (major UX upgrade)
- **Phase 3:** Progress visibility (engagement)
- **Phase 4:** Learning depth (education quality)

This PRD is a living document. Update as phases complete.
