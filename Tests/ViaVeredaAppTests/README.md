# ViaVeredaApp Tests

Unit tests for SwiftUI views using ViewInspector and XCTest.

## Setup Required

These tests need to be added to a **Unit Test target** in Xcode (not the UI Test target).

### Step 1: Create Unit Test Target

1. Open `ViaVeredaApp.xcodeproj` in Xcode
2. Select the project in the navigator (top-level "ViaVeredaApp")
3. At the bottom of the target list, click the "+" button
4. Select "Unit Testing Bundle" (under iOS → Test)
5. Click "Next"
6. Configure the target:
   - **Product Name:** `ViaVeredaAppUnitTests`
   - **Team:** (your team)
   - **Organization Identifier:** (should auto-fill)
   - **Project:** ViaVeredaApp
   - **Target to be Tested:** ViaVeredaApp (the app target, NOT ViaVeredaAppUITests)
7. Click "Finish"
8. Delete the auto-generated test file (ViaVeredaAppUnitTests.swift) - we don't need it

### Step 2: Add Test Files to Target

1. In Project Navigator, find or create a group called "ViaVeredaAppUnitTests"
2. Right-click on `ViaVeredaAppUnitTests` group
3. Select "Add Files to ViaVeredaApp..."
4. Navigate to `Tests/ViaVeredaAppTests/`
5. Select all 3 `.swift` files:
   - `PracticeSessionViewTests.swift`
   - `PracticeCardViewTests.swift`
   - `ViewInspectorExtensions.swift`
6. **CRITICAL:** Uncheck "Copy items if needed" (files should reference originals)
7. **CRITICAL:** Ensure only `ViaVeredaAppUnitTests` target is checked (NOT ViaVeredaAppUITests)
8. Click "Add"

### Step 3: Add ViewInspector Package Dependency

1. Select the project (top-level) in Project Navigator
2. In the main editor, select the **ViaVeredaApp project** (not a target)
3. Go to "Package Dependencies" tab
4. Click "+" button
5. Enter: `https://github.com/nalexn/ViewInspector`
6. Click "Add Package"
7. In the "Add to Target" dialog:
   - **Check:** ViaVeredaAppUnitTests
   - **Uncheck:** ViaVeredaApp (the app itself)
   - **Uncheck:** ViaVeredaAppUITests
8. Click "Add Package"

### Step 4: Verify @testable Import Access

The unit test target should automatically have @testable access to the app.

If you get build errors, verify in target settings:
1. Select `ViaVeredaAppUnitTests` target
2. Go to "Build Settings"
3. Search for "Enable Testability"
4. Ensure it's set to "Yes" for Debug

## Troubleshooting

### "Cannot find type 'PracticeSessionView' in scope"

**If you added files to ViaVeredaAppUITests:** This is wrong - UI test targets don't have @testable access to app code. Remove the files from ViaVeredaAppUITests and create a Unit Test target instead (see Step 1 above).

**If building from command line:** These tests can only run through Xcode, not via swift test or xcodebuild on the package. They require the app's Xcode project.

**If files aren't in Xcode yet:** The files are intentionally in the repo but won't compile standalone - they must be added to a Unit Test target in Xcode first.

### Bridging Header Prompt

If Xcode asks about creating a bridging header:
- Click **"Don't Create"**
- These tests are pure Swift (XCTest + ViewInspector)
- No Objective-C bridging header is needed

The prompt appears because XCTest is built on Objective-C foundations, but the tests themselves are pure Swift. This is normal and safe to dismiss.

## Running Tests

### From Xcode
- Cmd+U to run all tests (or Cmd+Ctrl+U for the current test file)
- Cmd+6 to open Test Navigator
- Click the diamond next to individual test methods
- Right-click on `ViaVeredaAppUnitTests` scheme to run only unit tests

### From Command Line
```bash
# Run all tests (UI tests + unit tests)
xcodebuild test -workspace viavereda.xcworkspace -scheme ViaVeredaApp \
  -destination 'platform=iOS Simulator,name=iPhone 14 Pro'

# Run only unit tests (faster, no simulator UI needed)
xcodebuild test -workspace viavereda.xcworkspace -scheme ViaVeredaApp \
  -destination 'platform=iOS Simulator,name=iPhone 14 Pro' \
  -only-testing:ViaVeredaAppUnitTests

# Run only specific test class
xcodebuild test -workspace viavereda.xcworkspace -scheme ViaVeredaApp \
  -destination 'platform=iOS Simulator,name=iPhone 14 Pro' \
  -only-testing:ViaVeredaAppUnitTests/PracticeSessionViewTests
```

## What These Tests Verify

### PracticeSessionViewTests
- ✅ Uses `.background` modifier instead of `ZStack` (prevents keyboard avoidance regression)
- ✅ Main content has proper frame modifiers for expansion
- ✅ Progress view exists and is accessible
- ✅ Practice card content is in expandable Group

### PracticeCardViewTests
- ✅ TextField exists for answer input
- ✅ Submit button is present
- ✅ Adaptive spacing based on keyboard focus
- ✅ Spacer element for keyboard response
- ✅ Tense indicator displays
- ✅ Glass card styling applied

## Why These Tests Matter

These tests prevent regressions like the keyboard hiding the text input (fixed in commit c6c0d88).

Without ViewInspector, we can't verify:
- View hierarchy structure
- Modifier application
- Child view existence

With ViewInspector, we can catch layout issues in CI/CD without needing simulator tests.
