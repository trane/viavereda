# Fix Xcode Project Structure Post-Modularization

**Date:** 2026-01-09
**Status:** Ready for Execution
**Executor:** Sonnet
**Reference:** [docs/ideas/2026-01-08-modularize-codebase.md](../ideas/2026-01-08-modularize-codebase.md)

---

## Problem Summary

After the modularization refactor, the Xcode project has structural issues that don't match the target architecture. The project works but has:

1. **Broken references** showing as "Recovered References" and red error icons
2. **Test directory** in wrong location (`ViaVeredaAppUnitTests/` instead of `Tests/UnitTests/`)
3. **Duplicate data files** in `ViaVeredaApp/` that already exist in `data/`
4. **Empty/stale groups** (Frameworks, Sources/Data)
5. **Design files** still in app Sources instead of ViaVeredaUI package or proper location

---

## Current vs Target Structure

### Current Filesystem
```
ViaVeredaApp/
├── app-data.json              ← DUPLICATE (exists in data/)
├── app-data-sampled.json      ← DUPLICATE (exists in data/)
├── Assets.xcassets
├── Sources/
│   ├── Adapters/              ← Empty
│   ├── AppDataCache.swift
│   ├── AppDependencies.swift
│   ├── ContentView.swift
│   ├── DependencyInjection/
│   ├── Design/                ← Should move (BackgroundView, Navigation)
│   │   ├── BackgroundView.swift
│   │   └── Navigation.swift
│   ├── Features/
│   ├── Info.plist
│   ├── Localization/
│   └── ViaVeredaApp.swift
├── ViaVeredaApp.xcodeproj/
└── ViaVeredaAppUnitTests/     ← Wrong location
    └── *.swift (12 test files)
```

### Target Filesystem
```
ViaVeredaApp/
├── Assets.xcassets
├── Sources/
│   ├── App/                   ← App-level files
│   │   ├── ViaVeredaApp.swift
│   │   ├── AppDependencies.swift
│   │   ├── AppDataCache.swift
│   │   └── ContentView.swift
│   ├── Adapters/              ← Core→UI mapping (if needed)
│   ├── DependencyInjection/
│   ├── Features/
│   │   └── ... (includes Navigation.swift, BackgroundView.swift)
│   ├── Localization/
│   └── Info.plist
├── Tests/
│   └── UnitTests/             ← Renamed from ViaVeredaAppUnitTests
│       └── *.swift
└── ViaVeredaApp.xcodeproj/
```

### Xcode Project Issues (from screenshots)
- `Recovered References` group containing `app-data` and `app-data-sampled`
- `Sources/Data` group with red error icons (broken references)
- Empty `Frameworks` group
- `ViaVeredaAppUnitTests` as top-level group instead of under `Tests/`

---

## Execution Plan

### Phase 1: Filesystem Cleanup

#### Step 1.1: Remove Duplicate Data Files
```bash
# These are duplicates of files in data/ - verify first
diff ViaVeredaApp/app-data.json data/app-data.json
diff ViaVeredaApp/app-data-sampled.json data/app-data-sampled.json

# If identical, remove the duplicates
rm ViaVeredaApp/app-data.json
rm ViaVeredaApp/app-data-sampled.json
```

**Checkpoint:** Verify `data/app-data.json` still exists and app doesn't reference the ViaVeredaApp copies.

#### Step 1.2: Reorganize Test Directory
```bash
# Create proper test directory structure
mkdir -p ViaVeredaApp/Tests/UnitTests

# Move test files
mv ViaVeredaApp/ViaVeredaAppUnitTests/* ViaVeredaApp/Tests/UnitTests/

# Remove old directory
rmdir ViaVeredaApp/ViaVeredaAppUnitTests
```

**Checkpoint:** `ls ViaVeredaApp/Tests/UnitTests/` shows all 12 test files.

#### Step 1.3: Create App Subfolder and Move Files
```bash
# Create App subfolder
mkdir -p ViaVeredaApp/Sources/App

# Move app-level files
mv ViaVeredaApp/Sources/ViaVeredaApp.swift ViaVeredaApp/Sources/App/
mv ViaVeredaApp/Sources/AppDependencies.swift ViaVeredaApp/Sources/App/
mv ViaVeredaApp/Sources/AppDataCache.swift ViaVeredaApp/Sources/App/
mv ViaVeredaApp/Sources/ContentView.swift ViaVeredaApp/Sources/App/
```

#### Step 1.4: Move Design Files to Features
```bash
# Move Design files into Features (they're app-specific UI helpers)
mv ViaVeredaApp/Sources/Design/BackgroundView.swift ViaVeredaApp/Sources/Features/
mv ViaVeredaApp/Sources/Design/Navigation.swift ViaVeredaApp/Sources/Features/

# Remove empty Design folder
rmdir ViaVeredaApp/Sources/Design
```

**Alternative:** If these are truly design-system components, move them to `Packages/ViaVeredaUI/Sources/Components/` instead.

#### Step 1.5: Clean Up Empty Adapters (Optional)
```bash
# If Adapters folder is empty and not needed yet, remove it
rmdir ViaVeredaApp/Sources/Adapters 2>/dev/null || true
```

---

### Phase 2: Xcode Project File Cleanup

**IMPORTANT:** This phase requires careful Xcode project manipulation. Back up first:
```bash
cp -r ViaVeredaApp/ViaVeredaApp.xcodeproj ViaVeredaApp/ViaVeredaApp.xcodeproj.backup
```

#### Step 2.1: Open Workspace in Xcode
```bash
open viavereda.xcworkspace
```

#### Step 2.2: Remove Broken References
In Xcode Project Navigator:

1. **Remove "Recovered References" group:**
   - Right-click on "Recovered References" folder
   - Select "Delete" → "Remove Reference" (NOT Move to Trash)

2. **Remove "Sources/Data" group (if showing errors):**
   - Expand Sources group
   - If there's a "Data" folder with red icons, right-click → "Delete" → "Remove Reference"

3. **Remove empty "Frameworks" group:**
   - Right-click on "Frameworks" folder
   - Select "Delete" → "Remove Reference"

#### Step 2.3: Update Source File References

1. **Remove old file references:**
   - In Project Navigator, find files that were moved (ViaVeredaApp.swift, etc.)
   - If they show as missing (red), select and delete reference

2. **Add new file references:**
   - Right-click on "Sources" group
   - "Add Files to ViaVeredaApp..."
   - Navigate to `ViaVeredaApp/Sources/App/`
   - Select all files, ensure "Create groups" is selected
   - Click Add

3. **Verify Features folder includes moved files:**
   - Check that BackgroundView.swift and Navigation.swift appear under Features

#### Step 2.4: Update Test Target References

1. **Remove old test group:**
   - Find "ViaVeredaAppUnitTests" in Project Navigator
   - If files show as missing, delete the group reference

2. **Create new test group structure:**
   - Right-click on ViaVeredaApp project
   - "New Group" → name it "Tests"
   - Right-click on "Tests" → "New Group" → name it "UnitTests"
   - "Add Files to ViaVeredaApp..."
   - Navigate to `ViaVeredaApp/Tests/UnitTests/`
   - Select all test files
   - **Important:** Ensure they're added to the `ViaVeredaAppUnitTests` target

3. **Verify test target membership:**
   - Select any test file
   - In File Inspector (right panel), verify "Target Membership" shows ViaVeredaAppUnitTests checked

#### Step 2.5: Update Build Settings (If Needed)

If tests fail to find source files after reorganization:

1. Select ViaVeredaApp project
2. Select ViaVeredaAppUnitTests target
3. Go to "Build Settings"
4. Search for "Search Paths"
5. Verify paths are correct or remove hardcoded paths

---

### Phase 3: Verification

#### Step 3.1: Build the App
```bash
xcodebuild build -scheme ViaVeredaApp -destination 'platform=iOS Simulator,name=iPhone 14 Pro' 2>&1 | xcsift -f toon && echo "✅ Build passed" || echo "❌ Build failed"
```

#### Step 3.2: Run Tests
```bash
xcodebuild test -scheme ViaVeredaApp -destination 'platform=iOS Simulator,name=iPhone 14 Pro' 2>&1 | xcsift -f toon && echo "✅ Tests passed" || echo "❌ Tests failed"
```

#### Step 3.3: Verify Package Tests
```bash
swift test --package-path Packages/ViaVeredaCore && echo "✅ Core tests passed"
swift test --package-path Packages/ViaVeredaUI && echo "✅ UI tests passed"
```

#### Step 3.4: Visual Verification in Xcode
After changes, Project Navigator should show:
```
ViaVeredaApp
├── Assets
├── Sources
│   ├── App
│   │   ├── ViaVeredaApp.swift
│   │   ├── AppDependencies.swift
│   │   ├── AppDataCache.swift
│   │   └── ContentView.swift
│   ├── DependencyInjection
│   ├── Features
│   │   ├── BackgroundView.swift
│   │   ├── Navigation.swift
│   │   └── ... (other feature folders)
│   ├── Localization
│   └── Info.plist
├── Tests
│   └── UnitTests
│       └── *.swift (12 test files)
├── Products
├── ViaVeredaCore
└── ViaVeredaUI
```

**No** "Recovered References", **no** "Frameworks", **no** red error icons.

---

## Rollback Plan

If something goes wrong:
```bash
# Restore Xcode project from backup
rm -rf ViaVeredaApp/ViaVeredaApp.xcodeproj
mv ViaVeredaApp/ViaVeredaApp.xcodeproj.backup ViaVeredaApp/ViaVeredaApp.xcodeproj

# Restore git state for filesystem changes
git checkout -- ViaVeredaApp/
```

---

## Success Criteria

- [ ] No "Recovered References" in Project Navigator
- [ ] No red error icons on any files/folders
- [ ] No empty "Frameworks" group
- [ ] Tests located at `ViaVeredaApp/Tests/UnitTests/`
- [ ] App files located at `ViaVeredaApp/Sources/App/`
- [ ] No duplicate data files in `ViaVeredaApp/`
- [ ] `xcodebuild build` succeeds
- [ ] `xcodebuild test` succeeds (all tests pass)
- [ ] App runs correctly on simulator

---

## Notes for Executor

1. **Xcode project files are fragile** - make sure to back up before Phase 2
2. **Target membership matters** - when adding test files, verify they're in the test target
3. **Don't delete actual files** - only remove references when files have moved
4. **Check exit codes** - xcsift has a bug that reports success even when tests fail; always use `&& echo "✅" || echo "❌"` pattern
5. **Commit after each phase** - easier to rollback if something breaks
