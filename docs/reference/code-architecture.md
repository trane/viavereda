# Code Architecture

**Quick Reference for Agents** | Full spec: `docs/ideas/2026-01-08-modularize-codebase.md`

---

## TL;DR (Read This First)

```
viavereda.xcworkspace/          <- ALWAYS open this, never .xcodeproj directly
├── ViaVeredaApp/               <- App glue (composes Core + UI)
│   ├── Sources/
│   │   ├── App/                <- Entry point, dependency injection
│   │   ├── Features/           <- Screens (Home, Practice, Settings, Stats)
│   │   └── Localization/       <- Strings
│   └── Tests/UnitTests/        <- App-level tests (ViewInspector)
└── Packages/
    ├── ViaVeredaCore/          <- Domain + Persistence (NO UI imports)
    └── ViaVeredaUI/            <- Design system (NO Core imports)
```

**The Golden Rule:** Core and UI never import each other. App bridges them.

---

## Where Does This Code Go?

Use this decision tree:

```
Is it business logic, data models, or persistence?
  YES → ViaVeredaCore

Is it a reusable UI component, color, or typography?
  YES → ViaVeredaUI

Is it a screen/feature that combines Core data with UI?
  YES → ViaVeredaApp/Sources/Features/

Is it app configuration, entry point, or DI?
  YES → ViaVeredaApp/Sources/App/

Is it a mapping between Core types and UI protocols?
  YES → ViaVeredaApp/Sources/Features/ (as extension)
```

### Quick Lookup Table

| Code Type | Location | Example |
|-----------|----------|---------|
| Domain models | `Packages/ViaVeredaCore/Sources/Domain/` | `Card`, `Preset`, `TenseGroup` |
| SwiftData entities | `Packages/ViaVeredaCore/Sources/Persistence/` | `PracticeRecordEntity` |
| Repositories | `Packages/ViaVeredaCore/Sources/Persistence/` | `PracticeRepository` |
| Services/algorithms | `Packages/ViaVeredaCore/Sources/Services/` | `CardSelector`, `SessionCoordinator` |
| Design tokens | `Packages/ViaVeredaUI/Sources/Theme/` | Colors, typography |
| Reusable components | `Packages/ViaVeredaUI/Sources/Components/` | Buttons, cards |
| Feature screens | `ViaVeredaApp/Sources/Features/<Name>/` | `HomeView`, `PracticeSessionView` |
| ViewModels | `ViaVeredaApp/Sources/Features/<Name>/` | `HomeViewModel` |
| App entry/DI | `ViaVeredaApp/Sources/App/` | `ViaVeredaApp.swift`, `AppDependencies` |
| App-level tests | `ViaVeredaApp/Tests/UnitTests/` | ViewInspector tests |

---

## Module Details (Read When Working in That Area)

### ViaVeredaCore

**Purpose:** Domain logic + persistence. Zero UI knowledge.

**Owns:**
- All SwiftData `@Model` types and the `ModelContainer`
- Repository protocols and implementations
- Services: `CardSelector`, `SessionCoordinator`, `StatsCalculator`, etc.
- Domain value types: `Card`, `Preset`, `TenseGroup`, etc.

**Rules:**
- Everything public must be marked `public`
- SwiftData models must be `public final class`
- Never import SwiftUI or ViaVeredaUI
- App sees only protocols, not concrete implementations

**Testing:** `swift test --package-path Packages/ViaVeredaCore`

### ViaVeredaUI

**Purpose:** Design system. Zero business logic.

**Owns:**
- Theme (colors, typography)
- Reusable UI components
- Display protocols (e.g., `CardDisplayable`)

**Rules:**
- Never import ViaVeredaCore
- Use `Bundle.module` for package resources
- Define protocols for data it displays (App provides conformances)

**Testing:** `swift test --package-path Packages/ViaVeredaUI`

### ViaVeredaApp

**Purpose:** Composition root. Glues Core + UI together.

**Owns:**
- Feature screens (Views + ViewModels)
- Dependency injection (`AppDependencies`)
- Localization strings
- App-specific UI helpers (`BackgroundView`, `Navigation`)

**Rules:**
- Import both ViaVeredaCore and ViaVeredaUI
- Create adapter extensions (Core types conform to UI protocols)
- ViewModels use Core services, Views use UI components

**Testing:** `xcodebuild test -scheme ViaVeredaApp ...`

---

## Common Patterns

### Adapter Pattern (Core → UI)

UI defines what it needs:
```swift
// In ViaVeredaUI
public protocol CardDisplayable {
    var frontText: String { get }
    var backText: String { get }
}
```

App bridges Core to UI:
```swift
// In ViaVeredaApp (extension in Features/)
extension Card: CardDisplayable {
    var frontText: String { portuguese }
    var backText: String { english }
}
```

### Dependency Injection

All dependencies flow through `AppDependencies`:
```swift
// ViaVeredaApp/Sources/App/AppDependencies.swift
@MainActor
public final class AppDependencies {
    public let modelContainer: ModelContainer
    public let practiceRepository: PracticeRepository
    public let cardSelector: CardSelector
    // ... factory methods for ViewModels
}
```

### Feature Organization

Each feature has its own folder:
```
Features/
├── Home/
│   ├── HomeView.swift
│   └── HomeViewModel.swift
├── Practice/
│   ├── PracticeSessionView.swift
│   ├── PracticeSessionViewModel.swift
│   └── ... (related views)
└── Settings/
    └── ...
```

---

## Anti-Patterns (Don't Do This)

| Anti-Pattern | Why It's Bad | Do This Instead |
|--------------|--------------|-----------------|
| UI importing Core | Tight coupling | UI defines protocols, App adapts |
| Core importing UI | Inverted dependency | Core stays pure domain |
| SwiftData in Views | Breaks testability | Use repository protocols |
| Business logic in Views | Hard to test | Extract to ViewModel/Service |
| Hardcoded colors in Features | Inconsistent theming | Use ViaVeredaUI theme |
| Reading `data/*.json` directly | Token waste (~7MB) | Use `docs/data-summary.md` |

---

## Testing Pyramid

```
Level 3: Snapshot Tests (ViaVeredaApp only, requires Simulator)
Level 2: View Logic Tests (ViewInspector, no Simulator)
Level 1: ViewModel/Business Logic (Swift Testing, no Simulator) ← Most tests here
```

**Test locations:**
- `Packages/ViaVeredaCore/Tests/` - Domain/service tests
- `Packages/ViaVeredaUI/Tests/` - Component tests
- `ViaVeredaApp/Tests/UnitTests/` - Feature/ViewModel tests

**Run all package tests (fast, no Simulator):**
```bash
swift test --package-path Packages/ViaVeredaCore && swift test --package-path Packages/ViaVeredaUI
```

---

## When to Read the Full Spec

Read `docs/ideas/2026-01-08-modularize-codebase.md` if:
- Extracting a new package
- Changing SwiftData schema ownership
- Modifying the workspace structure
- Adding new CI stages
