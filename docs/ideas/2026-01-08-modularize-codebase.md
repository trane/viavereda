# Modularization Spec: Via Vereda
**Date:** 2026-01-08
**Status:** Approved Spec

---

## Executive Summary

This document specifies the architectural restructuring of the ViaVereda iOS project from a "Monolithic Hybrid" structure to a **Modular Workspace** architecture. This spec captures all architectural decisions, step-by-step migration instructions, and testing strategy.

---

## 1. Architectural Decisions

### 1.1 Target Structure

```text
ViaVereda.xcworkspace/          ← THE entry point (always open this)
├── ViaVeredaApp/               ← App Target (the glue)
│   ├── ViaVeredaApp.xcodeproj
│   ├── Sources/
│   │   ├── App/                ← AppDelegate, CompositionRoot
│   │   ├── Features/           ← Practice, Stats, Settings (until extracted)
│   │   └── Adapters/           ← Core → UI mapping extensions
│   └── Tests/
│       ├── IntegrationTests/
│       └── SnapshotTests/
└── Packages/
    ├── ViaVeredaCore/          ← Domain + Persistence
    │   ├── Package.swift
    │   ├── Sources/
    │   │   ├── Domain/         ← Card, Preset, etc.
    │   │   ├── Persistence/    ← SwiftData, Repositories
    │   │   └── Services/       ← SessionCoordinator, SpacedRepetition
    │   └── Tests/
    └── ViaVeredaUI/            ← Design System
        ├── Package.swift
        ├── Sources/
        │   ├── Theme/          ← Colors, Typography
        │   ├── Components/     ← Buttons, Cards, etc.
        │   └── Protocols/      ← CardDisplayable, etc.
        └── Tests/
```

### 1.2 SwiftData Ownership

**Decision:** Core owns the ModelContainer entirely.

- `ViaVeredaCore` initializes and owns the `ModelContainer` internally
- App sees only repository protocols (e.g., `CardRepository`, `PresetRepository`)
- All schema migrations live inside Core's initialization logic
- App never touches `ModelContext` directly

```swift
// ViaVeredaCore exposes:
public protocol CardRepository {
    func fetch() async throws -> [Card]
    func save(_ card: Card) async throws
    // ...
}

// ViaVeredaCore provides:
public final class CoreContainer {
    public static let shared = CoreContainer()
    public let cardRepository: CardRepository
    // ... internally owns ModelContainer
}
```

### 1.3 Dependency Direction

**Decision:** UI is Core-agnostic. App handles mapping.

```
┌─────────────────┐
│  ViaVeredaApp   │ ← imports both, creates adapters
└────────┬────────┘
         │
    ┌────┴────┐
    ▼         ▼
┌───────┐  ┌───────┐
│ Core  │  │  UI   │ ← DO NOT import each other
└───────┘  └───────┘
```

**ViaVeredaUI** defines protocols for what it needs to display:

```swift
// In ViaVeredaUI/Sources/Protocols/CardDisplayable.swift
public protocol CardDisplayable {
    var frontText: String { get }
    var backText: String { get }
    var isDue: Bool { get }
}

public struct CardView: View {
    let card: CardDisplayable
    // ...
}
```

**ViaVeredaApp** creates the adapter:

```swift
// In ViaVeredaApp/Sources/Adapters/Card+Displayable.swift
import ViaVeredaCore
import ViaVeredaUI

extension Card: CardDisplayable {
    var frontText: String { portuguese }
    var backText: String { english }
    var isDue: Bool { nextReviewDate <= Date() }
}
```

### 1.4 Asset Ownership

**Decision:** UI owns design system, App owns content.

| Asset Type | Owner | Examples |
|------------|-------|----------|
| Colors | ViaVeredaUI | BrazilianTheme, semantic colors |
| Typography | ViaVeredaUI | Font styles, text modifiers |
| Reusable components | ViaVeredaUI | Buttons, Cards, Loaders |
| Content images | ViaVeredaApp | Card illustrations, onboarding art |
| App icons | ViaVeredaApp | AppIcon asset catalog |
| Localized strings | ViaVeredaApp | Localizable.strings |

**Note:** ViaVeredaUI uses `Bundle.module` for its assets:

```swift
// In ViaVeredaUI
extension Color {
    public static let brazilianGreen = Color("BrazilianGreen", bundle: .module)
}
```

### 1.5 Preview Strategy

**Decision:** Each package creates its own mocks for previews.

- ViaVeredaUI defines internal mock conformances for `CardDisplayable`, etc.
- No cross-package preview dependencies
- Slight duplication is acceptable for zero coupling

```swift
// In ViaVeredaUI/Sources/Components/CardView.swift
#Preview {
    CardView(card: PreviewMocks.sampleCard)
}

// In ViaVeredaUI/Sources/Internal/PreviewMocks.swift (internal, not public)
enum PreviewMocks {
    static let sampleCard = MockCard(
        frontText: "Bom dia",
        backText: "Good morning",
        isDue: true
    )
}
```

### 1.6 Feature Extraction Threshold

**Decision:** Domain-boundary extraction.

Features are extracted into their own package **only when** they have distinct domain logic:

| Feature | Extract? | Reasoning |
|---------|----------|-----------|
| Practice | Yes (Phase 2) | Has SessionCoordinator, SpacedRepetition algorithm |
| Stats | Maybe | Depends on complexity of analytics logic |
| Settings | No | Pure UI, no domain logic |
| Onboarding | No | Pure UI, no domain logic |

Until extracted, features live in `ViaVeredaApp/Sources/Features/`.

---

## 2. Testing Strategy

### 2.1 Three-Tier Testing Pyramid

```
                    ┌─────────────────────┐
                    │  Snapshot Tests     │  ← Simulator (App only)
                    │  (Level 3)          │
                    └─────────────────────┘
               ┌────────────────────────────────┐
               │  View Logic Tests (SwiftLens)  │  ← No Simulator
               │  (Level 2 - if needed)         │
               └────────────────────────────────┘
    ┌──────────────────────────────────────────────────────┐
    │  ViewModel / Business Logic Tests (Swift Testing)    │  ← No Simulator
    │  (Level 1 - the bulk)                                │
    └──────────────────────────────────────────────────────┘
```

### 2.2 Level 1: ViewModel Logic Tests

- **Tool:** Swift Testing framework (Xcode 16+)
- **Location:** `ViaVeredaCore/Tests/`, `ViaVeredaApp/Tests/UnitTests/`
- **Coverage:** 100% of business logic
- **Speed:** Milliseconds
- **Environment:** macOS (No Simulator)

```swift
// Example: Testing SpacedRepetition
@Test func nextReviewDate_afterCorrectAnswer_increasesInterval() {
    let card = Card(interval: 1)
    let result = SpacedRepetition.calculate(card: card, quality: .correct)
    #expect(result.interval > 1)
}
```

### 2.3 Level 2: View Logic Tests (SwiftLens)

- **Tool:** SwiftLens (modern ViewInspector alternative)
- **Location:** `ViaVeredaUI/Tests/`
- **Coverage:** Conditional logic in Views (e.g., "Show this View only if...")
- **Speed:** Fast unit tests
- **Environment:** macOS (No Simulator)
- **Note:** Only add if needed. Most logic should be in ViewModels.

### 2.4 Level 3: Snapshot Tests

- **Tool:** SnapshotTesting (Point-Free)
- **Location:** `ViaVeredaApp/Tests/SnapshotTests/` (App only, not in UI package)
- **Coverage:** 1 representative snapshot per screen/component state
- **Speed:** Seconds
- **Environment:** Simulator (strict device configuration)

```swift
// Example: Snapshot test for PracticeView
func testPracticeView_withDueCard() {
    let view = PracticeView(viewModel: .preview(state: .showingCard))
    assertSnapshot(of: view, as: .image(layout: .device(config: .iPhone14Pro)))
}
```

### 2.5 CI Pipeline

| Stage | What | Where | Simulator? |
|-------|------|-------|------------|
| PR (fast) | `swift test` on all packages | `Packages/ViaVeredaCore`, `Packages/ViaVeredaUI` | No |
| Merge to main | Full test suite | `ViaVeredaApp` via `xcodebuild test` | Yes |

**scripts/test-packages.sh:**
```bash
#!/bin/bash
set -e
for pkg in Packages/*/; do
    echo "Testing $pkg..."
    swift test --package-path "$pkg"
done
```

---

## 3. Migration Plan

### 3.1 Strategy

**Decision:** Big-bang on a feature branch.

- Create `feature/modularize` branch
- Complete all of Phase 1 before merging
- App may be temporarily broken during migration
- Timebox to avoid branch divergence (target: 1-2 focused sessions)

### 3.2 Phase 1: The Big Move (Step-by-Step)

#### Step 1: Create the Workspace

```bash
# Terminal commands
cd /path/to/viavereda

# Create workspace directory structure
mkdir -p ViaVereda.xcworkspace/xcshareddata
```

Create `ViaVereda.xcworkspace/contents.xcworkspacedata`:
```xml
<?xml version="1.0" encoding="UTF-8"?>
<Workspace
   version = "1.0">
   <FileRef
      location = "group:ViaVeredaApp/ViaVeredaApp.xcodeproj">
   </FileRef>
   <FileRef
      location = "group:Packages/ViaVeredaCore">
   </FileRef>
   <FileRef
      location = "group:Packages/ViaVeredaUI">
   </FileRef>
</Workspace>
```

**Checkpoint:** Open `ViaVereda.xcworkspace` in Xcode. It should show (empty) references.

#### Step 2: Create Package Directory Structure

```bash
mkdir -p Packages/ViaVeredaCore/Sources
mkdir -p Packages/ViaVeredaCore/Tests
mkdir -p Packages/ViaVeredaUI/Sources
mkdir -p Packages/ViaVeredaUI/Tests
```

#### Step 3: Create ViaVeredaCore Package.swift

Create `Packages/ViaVeredaCore/Package.swift`:
```swift
// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "ViaVeredaCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "ViaVeredaCore", targets: ["ViaVeredaCore"]),
    ],
    dependencies: [
        // Add dependencies here (e.g., swift-testing for tests)
    ],
    targets: [
        .target(
            name: "ViaVeredaCore",
            dependencies: [],
            path: "Sources"
        ),
        .testTarget(
            name: "ViaVeredaCoreTests",
            dependencies: ["ViaVeredaCore"],
            path: "Tests"
        ),
    ]
)
```

#### Step 4: Create ViaVeredaUI Package.swift

Create `Packages/ViaVeredaUI/Package.swift`:
```swift
// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "ViaVeredaUI",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "ViaVeredaUI", targets: ["ViaVeredaUI"]),
    ],
    dependencies: [
        // SnapshotTesting, SwiftLens if needed
    ],
    targets: [
        .target(
            name: "ViaVeredaUI",
            dependencies: [],
            path: "Sources",
            resources: [.process("Resources")]  // For asset catalogs
        ),
        .testTarget(
            name: "ViaVeredaUITests",
            dependencies: ["ViaVeredaUI"],
            path: "Tests"
        ),
    ]
)
```

**Checkpoint:** Run `swift build --package-path Packages/ViaVeredaCore` (should succeed with empty target).

#### Step 5: Move Core Sources

```bash
# Move existing Core code
mv Sources/ViaVeredaCore/* Packages/ViaVeredaCore/Sources/

# Move existing Core tests
mv Tests/ViaVeredaCoreTests/* Packages/ViaVeredaCore/Tests/

# Clean up old directories
rmdir Sources/ViaVeredaCore
rmdir Tests/ViaVeredaCoreTests
```

**Checkpoint:** `swift test --package-path Packages/ViaVeredaCore` should pass.

#### Step 6: Extract UI Package

```bash
# Move Design folder to UI package
mv ViaVereda/Design/* Packages/ViaVeredaUI/Sources/

# Create Resources folder for asset catalogs
mkdir -p Packages/ViaVeredaUI/Sources/Resources
# Move any .xcassets here
```

**Checkpoint:** `swift build --package-path Packages/ViaVeredaUI` should succeed.

#### Step 7: Consolidate App Sources

```bash
# Create App source structure
mkdir -p ViaVeredaApp/Sources/App
mkdir -p ViaVeredaApp/Sources/Features
mkdir -p ViaVeredaApp/Sources/Adapters

# Move remaining ViaVereda code to App
mv ViaVereda/Features/* ViaVeredaApp/Sources/Features/
mv ViaVereda/App/* ViaVeredaApp/Sources/App/
# (Adjust paths based on actual structure)
```

#### Step 8: Update Xcode Project References

**In Xcode (ViaVeredaApp.xcodeproj):**

1. **Remove old file references:**
   - In Project Navigator, select files that were moved
   - Press Delete → "Remove Reference" (NOT "Move to Trash")

2. **Add new file references:**
   - Right-click on ViaVeredaApp group → "Add Files to ViaVeredaApp"
   - Navigate to `ViaVeredaApp/Sources/`
   - Select all folders, ensure "Create groups" is selected
   - Click Add

3. **Link local packages:**
   - Select ViaVeredaApp project in navigator
   - Select ViaVeredaApp target → "General" tab
   - Scroll to "Frameworks, Libraries, and Embedded Content"
   - Click "+" → "Add Other..." → "Add Package Dependency..."
   - Click "Add Local..." → Navigate to `Packages/ViaVeredaCore` → Add
   - Repeat for `Packages/ViaVeredaUI`

**Checkpoint:** Build the App target (Cmd+B). Fix any import errors.

#### Step 9: Create Adapter Extensions

Create `ViaVeredaApp/Sources/Adapters/Card+Displayable.swift`:
```swift
import ViaVeredaCore
import ViaVeredaUI

extension Card: CardDisplayable {
    public var frontText: String { portuguese }
    public var backText: String { english }
    public var isDue: Bool { nextReviewDate <= Date() }
}
```

**Checkpoint:** App builds and runs on Simulator.

#### Step 10: Clean Up Root

```bash
# Remove old root Package.swift (if it only defined Core)
rm Package.swift

# Remove empty directories
rmdir Sources 2>/dev/null || true
rmdir Tests 2>/dev/null || true
rmdir ViaVereda 2>/dev/null || true
```

#### Step 11: Verify Everything

```bash
# Test Core package
swift test --package-path Packages/ViaVeredaCore

# Test UI package
swift test --package-path Packages/ViaVeredaUI

# Build and test App (from Xcode or command line)
xcodebuild test \
  -workspace ViaVereda.xcworkspace \
  -scheme ViaVeredaApp \
  -destination 'platform=iOS Simulator,name=iPhone 14 Pro'
```

**Final Checkpoint:** All tests pass. App runs correctly.

### 3.3 Phase 2: Feature Extraction (Future)

Only after Phase 1 is stable:

1. Identify features with distinct domain logic (Practice)
2. Create `Packages/ViaVeredaPractice/`
3. Move `ViaVeredaApp/Sources/Features/Practice/` → package
4. Update imports and adapters
5. Repeat for other domain-heavy features

---

## 4. Day-to-Day Workflow

### Opening the Project

**Always open `ViaVereda.xcworkspace`** — never the `.xcodeproj` directly.

```bash
open ViaVereda.xcworkspace
```

### Running Tests

| What | Command |
|------|---------|
| All package tests (fast) | `./scripts/test-packages.sh` |
| Core tests only | `swift test --package-path Packages/ViaVeredaCore` |
| UI tests only | `swift test --package-path Packages/ViaVeredaUI` |
| App integration tests | Xcode: Cmd+U (or `xcodebuild test`) |

### Adding New Features

1. Start in `ViaVeredaApp/Sources/Features/NewFeature/`
2. If it grows domain logic, consider extraction to package
3. Keep UI components generic → extract to ViaVeredaUI
4. Keep business logic pure → lives in ViaVeredaCore

---

## 5. Common Gotchas

### Bundle.module for Package Resources

SPM packages use `Bundle.module` for resources, not `Bundle.main`:

```swift
// Wrong (will crash)
Image("logo", bundle: .main)

// Correct
Image("logo", bundle: .module)
```

### Public Access Modifiers

Everything exposed from a package must be `public`:

```swift
// In ViaVeredaCore - this won't be visible to App
struct Card { }  // internal by default

// Correct
public struct Card { }
```

### SwiftData Models in Packages

`@Model` classes must be `public` and final:

```swift
@Model
public final class Card {
    public var portuguese: String
    // ...

    public init(portuguese: String, ...) {
        self.portuguese = portuguese
    }
}
```

### Preview Canvas Issues

If previews don't work in packages, ensure:
1. The scheme is set to the package (not the App)
2. Build the package first (Cmd+B)
3. Restart Xcode if canvas is stuck

---

## 6. Success Criteria

Phase 1 is complete when:

- [ ] `ViaVereda.xcworkspace` opens and shows all packages + App
- [ ] `swift test --package-path Packages/ViaVeredaCore` passes
- [ ] `swift test --package-path Packages/ViaVeredaUI` passes
- [ ] App builds and runs on iOS Simulator
- [ ] All existing App tests pass
- [ ] No code in ViaVeredaUI imports ViaVeredaCore
- [ ] No code in ViaVeredaCore imports ViaVeredaUI
- [ ] Root-level `Package.swift` is removed
- [ ] Root-level `Sources/` and `Tests/` directories are removed

---

## Appendix: Decision Log

| Topic | Decision | Rationale |
|-------|----------|-----------|
| SwiftData ownership | Core owns container | Maximum encapsulation; App sees only protocols |
| UI ↔ Core coupling | UI is Core-agnostic | Maximum independence; App handles mapping |
| Asset ownership | UI: system, App: content | Clean separation without duplication |
| Preview mocks | Each package owns mocks | Zero cross-package preview dependencies |
| Feature extraction | Domain-boundary threshold | Avoid over-modularization |
| Migration strategy | Big-bang on branch | Faster than incremental for focused work |
| Mapping layer tests | Integration tests only | Trust via end-to-end coverage |
| Package tests | swift test only (no Simulator) | Fast CI feedback |
| Snapshot tests | App only | Test assembled screens, not isolated components |
| Project entry point | Always .xcworkspace | Single source of truth |
