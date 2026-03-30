# Via Vereda Project Guidelines

## Project Structure

```
viavereda/
├── viavereda.xcworkspace/    ← iOS: ALWAYS open this, never .xcodeproj
├── ViaVeredaApp/             ← iOS app (glues Core + UI)
│   ├── Sources/App/          ← Entry point, DI
│   ├── Sources/Features/     ← Screens (Home, Practice, Settings, Stats)
│   └── Tests/UnitTests/      ← ViewInspector tests
├── Packages/
│   ├── ViaVeredaCore/        ← Domain + Persistence (NO UI)
│   └── ViaVeredaUI/          ← Design system (NO Core)
├── scripts/                  ← Node.js tooling (has its own package.json)
├── data/                     ← Generated data files (~7MB, don't read directly)
└── docs/                     ← Documentation
```

**iOS Architecture:** See `docs/reference/code-architecture.md` for where code goes.

**Scripts:** This project has **no root package.json**. All Node.js tooling lives in `scripts/`.

## Working with Scripts

**⚠️ IMPORTANT:** When working with anything in the `scripts/` directory, **read scripts/CLAUDE.md first**. It contains critical information about how to run TypeScript files correctly.

## Key Project Facts

- **Node.js v24.11.0** - Native TypeScript support (no tsx, ts-node, or flags needed)
- **No root package.json** - Don't create one, don't try to install root dependencies
- **scripts/package.json** - All Node.js dependencies and scripts live here
- **Type: module** - This project uses ESM (not CommonJS)

## Common Tasks

- Working on pipeline scripts → `cd scripts/` and read scripts/CLAUDE.md
- Running the full pipeline → `cd scripts && node run-pipeline.ts`
- Testing → `cd scripts && npm test`
- Type checking → `cd scripts && npm run typecheck`

## Before Installing Dependencies

**Always ask the user first.** This project has minimal dependencies by design.

---

## GitHub Copilot Integration

**For Copilot users:** This project includes a `.github/copilot-instructions.md` file that's automatically generated from all CLAUDE.md files in the repository.

- **When updating guidelines:** Edit the relevant CLAUDE.md file(s)
- **Automatic sync:** The pre-commit hook regenerates copilot-instructions.md
- **Manual regeneration:** Run `cd scripts && node build-copilot-instructions.ts`

---

## iOS Development Configuration

### xcsift (Token-Efficient Build Output)

This project uses [xcsift](https://github.com/ldomaradzki/xcsift) to reduce xcodebuild output tokens by 30-60%.

**Install:** `brew install ldomaradzki/tap/xcsift`

**⚠️ CRITICAL BUG:** xcsift does NOT reliably detect test failures. It may report `status: success` even when tests fail. **Always verify test results using one of these methods:**

```bash
# Method 1: Check exit code (most reliable)
xcodebuild test -scheme ViaVeredaApp -destination 'platform=iOS Simulator,name=iPhone 14 Pro' 2>&1 | xcsift -f toon
echo "Exit code: $?"  # 0 = success, 65 = test failure

# Method 2: Check raw output for "TEST FAILED" or "TEST SUCCEEDED"
xcodebuild test ... 2>&1 | tee >(xcsift -f toon) | grep -E "TEST (FAILED|SUCCEEDED)"

# Method 3: Run without xcsift when debugging test failures
xcodebuild test ... 2>&1 | tail -100
```

**Usage for builds (safe to use xcsift):**
```bash
# Build
xcodebuild build -scheme ViaVeredaApp -destination 'platform=iOS Simulator,name=iPhone 14 Pro' 2>&1 | xcsift -f toon
```

**Usage for tests (verify exit code):**
```bash
# Test (xcodebuild) - always check exit code
xcodebuild test -scheme ViaVeredaApp -destination 'platform=iOS Simulator,name=iPhone 14 Pro' 2>&1 | xcsift -f toon && echo "✅ Tests passed" || echo "❌ Tests failed"

# Test (swift test for packages)
swift test 2>&1 | xcsift -f toon && echo "✅ Tests passed" || echo "❌ Tests failed"
```

The `-f toon` flag outputs in Token-Oriented Object Notation, a compressed format optimized for LLM consumption.

### Xcode Project Structure

- **Workspace:** `viavereda.xcworkspace` ← Always open this
- **Project:** `ViaVeredaApp/ViaVeredaApp.xcodeproj`
- **Primary Scheme:** `ViaVeredaApp` (iOS app)
- **Packages:** `Packages/ViaVeredaCore`, `Packages/ViaVeredaUI`
- **Minimum iOS Version:** iOS 17.0

**Architecture:** See `docs/reference/code-architecture.md` for module boundaries and where code goes.

### Default Build Configuration

- **Scheme:** `ViaVeredaApp`
- **Destination:** `platform=iOS Simulator,name=iPhone 14 Pro`
- **Configuration:** `Debug` (default)
- **SDK:** Auto-resolved from Xcode (iOS 26+)

### Testing

**Test targets:**
- `ViaVeredaAppUnitTests` - App-level ViewInspector tests (`ViaVeredaApp/Tests/UnitTests/`)
- `ViaVeredaCoreTests` - Core domain/service tests (`Packages/ViaVeredaCore/Tests/`)
- `ViaVeredaUITests` - UI component tests (`Packages/ViaVeredaUI/Tests/`)

**Run package tests (fast, no Simulator):**
```bash
swift test --package-path Packages/ViaVeredaCore && swift test --package-path Packages/ViaVeredaUI
```

**Runtime logging in tests:**
The test scheme has `OS_ACTIVITY_MODE=disable` to suppress ViewInspector's purple runtime warnings (e.g., "Accessing Environment's value outside of being installed on a View"). If you need runtime logs for debugging, temporarily disable this in the scheme:
`ViaVeredaApp.xcscheme` → `TestAction` → `EnvironmentVariables` → set `isEnabled="NO"`

### Simulator Cleanup

After running tests, clean up simulators:
```bash
xcrun simctl shutdown all && xcrun simctl delete unavailable
```

---

## SwiftUI Best Practices

### Background Views and Keyboard Avoidance

**CRITICAL:** When using `BackgroundView` (or any view with `.ignoresSafeArea()`) in views that contain text input:

**❌ DON'T use ZStack:**
```swift
var body: some View {
    ZStack {
        BackgroundView()  // .ignoresSafeArea() breaks keyboard avoidance
        VStack { ... textField ... }
    }
}
```

**✅ DO use .background modifier:**
```swift
var body: some View {
    VStack { ... textField ... }
        .background {
            BackgroundView()  // Preserves keyboard avoidance
        }
}
```

**Why:** Views with `.ignoresSafeArea()` in a ZStack interfere with SwiftUI's automatic keyboard avoidance. The `.background { }` modifier keeps the background visible while preserving the parent view's keyboard avoidance behavior.

**Related commit:** c6c0d88 - fix: restore keyboard avoidance in practice view

---

## Agent Harness (Long-Running Work)

This project uses a structured agent harness based on [Anthropic's engineering guidance](https://www.anthropic.com/engineering/effective-harnesses-for-long-running-agents).

### Key Files

| File | Purpose |
|------|---------|
| `docs/features.json` | Feature backlog with status, steps, and dependencies |
| `docs/agent-progress.jsonl` | Append-only session log |
| `docs/agent-constraints.md` | Non-negotiable rules for agents |
| `docs/reference/data-summary.md` | Auto-generated data/ summary |
| `docs/REQUIREMENTS.md` | Living requirements document |
| `docs/CHANGELOG.md` | Generated from plans + git |

### Session Workflow

```
1. Run baseline tests (xcodebuild test ... 2>&1 | xcsift -f toon)
2. Review recent progress: tail -10 docs/agent-progress.jsonl
3. Get next feature via jq (see agent-constraints.md "Query Before Full Read")
4. Update feature status → "in_progress"
5. Implement (follow steps array)
6. Verify (run tests, check deliverable)
7. Commit with feature ID in message
8. Update feature status → "completed" or "awaiting_review"
9. Append to agent-progress.jsonl
```

**Token-efficient feature selection:**
```bash
# Get next actionable feature (pending + deps satisfied)
jq -r '
  (.features | map(select(.status == "completed")) | map(.id)) as $completed |
  .features | map(select(
    .status == "pending" and
    ((.depends_on // []) | all(. as $dep | $completed | contains([$dep])))
  )) | .[0]
' docs/features.json
```

### Hard Stops

**Stop immediately and await guidance if:**
- Test suite won't compile after 2 attempts
- Same command fails twice
- Uncertain about desired behavior
- Xcode project file changes needed

### Token Efficiency

**Never read raw data/ files.** They are ~7MB+ JSON.

Instead use:
- `docs/reference/data-summary.md` — Key statistics and schema shapes (auto-generated)
- `scripts/CLAUDE.md` — Pipeline-specific context

Only read `data/*.json` when explicitly changing the data pipeline.

### One Feature Per Session

Agents work on **one feature at a time**. Do not start another feature until the current one is complete or blocked.

See `docs/agent-constraints.md` for full rules.
