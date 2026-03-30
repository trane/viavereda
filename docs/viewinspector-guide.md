# ViewInspector Testing Guide

**Read this when:** Working on features with `verification: "viewinspector_test"`

**Source:** [ViewInspector 0.10.3](https://github.com/nalexn/ViewInspector)

---

## Specialized Guides (Read When Needed)

| Guide | Read When |
|-------|-----------|
| [viewinspector-gestures.md](viewinspector-gestures.md) | Testing tap, long press, drag, swipe, rotation, magnification |
| [viewinspector-popups.md](viewinspector-popups.md) | Testing alerts, sheets, action sheets, popovers, confirmation dialogs |
| [viewinspector-styles.md](viewinspector-styles.md) | Testing custom ButtonStyle, ToggleStyle, LabelStyle, etc. |

---

## CRITICAL Sections

**Read these before writing tests:**

1. **[What ViewInspector CANNOT Test](#critical-what-viewinspector-cannot-test)** - Avoid wasted effort on unsupported features
2. **[Test Environment Inconsistencies](#5-test-environment-inconsistencies-xcodebuild-vs-xcode-ide)** - Write tests that pass in both xcodebuild and Xcode IDE

---

## CRITICAL: What ViewInspector CANNOT Test

**Read this section when planning tests to avoid wasted effort.**

### Completely Unsupported (Use Simulator or Skip)

| View/Feature | Status | Alternative |
|--------------|--------|-------------|
| **Charts** | Not supported | Manual simulator test |
| **Table** (iOS 16+) | Not supported | Manual simulator test |
| **Gauge** | Not supported | Manual simulator test |
| **Map/MapKit** | Not supported | Manual simulator test |
| **Canvas** | Not supported (requires drawing context) | Skip or manual |
| **Metal/SceneKit views** | Not supported | Skip |
| **TimelineView** | Not supported | Manual simulator test |
| **ShareLink** | Not supported (system UI) | Manual simulator test |
| **PhotosPicker** | Not supported (system UI) | Manual simulator test |

### Limited Support (Workarounds Required)

| Feature | Limitation | Workaround |
|---------|------------|------------|
| **@GestureState** | Always reads initial value | Test callback invocation only |
| **Animations** | Can't verify animation state | Test before/after states |
| **Transitions** | Can't verify transition state | Test view presence only |
| **Keyboard** | Can't verify keyboard state | Manual simulator test |
| **Haptics** | Can't verify | Manual simulator test |
| **Context menus** | Partial support | See popups guide |
| **Drag-and-drop** | Limited | Test callbacks only |
| **Focus state** | Limited | Test binding changes |

### Requires Setup (See Popups Guide)

| Popup Type | Native API Works? |
|------------|-------------------|
| **ConfirmationDialog** | Yes - works directly |
| **Alert** (iOS 15+) | Yes - works directly |
| **Alert** (older) | No - needs wrapper |
| **Sheet** | No - needs wrapper |
| **FullScreenCover** | No - needs wrapper |
| **ActionSheet** | No - needs wrapper |
| **Popover** | No - needs wrapper |

---

## Quick Start

```swift
import XCTest
import ViewInspector
@testable import ViaVeredaApp

final class MyViewTests: XCTestCase {
    func testBasicInspection() throws {
        let sut = MyView()
        let text = try sut.inspect().text().string()
        XCTAssertEqual(text, "Hello")
    }
}
```

---

## Core Patterns

### 1. Traversing View Hierarchy

Chain calls matching your view structure:

```swift
// Direct path
try sut.inspect().vStack().text(0).string()
try sut.inspect().hStack().button(1).labelView().text().string()

// Skip compiler-inserted AnyView wrappers
try sut.inspect().implicitAnyView().text()
```

### 2. Finding Views Dynamically

Use `find()` when you don't know exact positions:

```swift
// By text content
try sut.inspect().find(text: "Submit")

// By view type
try sut.inspect().find(ViewType.Button.self)

// By custom view type
try sut.inspect().find(CardView.self)

// With conditions
try sut.inspect().find(ViewType.Text.self, where: {
    try $0.string().contains("Error")
})

// By accessibility
try sut.inspect().find(viewWithAccessibilityLabel: "Play")
try sut.inspect().find(viewWithAccessibilityIdentifier: "submit-button")

// Find all matches
let allButtons = try sut.inspect().findAll(ViewType.Button.self)
```

### 3. Testing User Interactions

```swift
// Buttons
try sut.inspect().find(ViewType.Button.self).tap()

// Text fields
try sut.inspect().find(ViewType.TextField.self).setInput("new text")

// Toggles
try sut.inspect().find(ViewType.Toggle.self).tap()

// Sliders
try sut.inspect().find(ViewType.Slider.self).setValue(0.5)
```

### 4. Testing @Binding (Synchronous)

Create bindings without @State for synchronous testing:

```swift
func testBindingUpdate() throws {
    let isOn = Binding<Bool>(wrappedValue: false)
    let sut = ToggleView(isOn: isOn)

    XCTAssertFalse(isOn.wrappedValue)
    try sut.inspect().toggle().tap()
    XCTAssertTrue(isOn.wrappedValue)
}
```

### 5. Testing @State/@ObservedObject (Asynchronous)

State requires async inspection because initialization happens during view hosting.

**Step 1: Add inspection hook to your view:**

```swift
// In your view (can be in #if DEBUG block)
struct MyView: View {
    @State private var count = 0

    // Add this property
    var didAppear: ((Self) -> Void)?

    var body: some View {
        VStack {
            Text("Count: \(count)")
            Button("Increment") { count += 1 }
        }
        .onAppear { didAppear?(self) }  // Add this
    }
}
```

**Step 2: Test with async inspection:**

```swift
func testStateChange() throws {
    var sut = MyView()

    let expectation = sut.on(\.didAppear) { view in
        // Initial state
        XCTAssertEqual(try view.find(text: "Count: 0").string(), "Count: 0")

        // Trigger action
        try view.find(ViewType.Button.self).tap()

        // Verify updated state
        XCTAssertEqual(try view.find(text: "Count: 1").string(), "Count: 1")
    }

    ViewHosting.host(view: sut)
    defer { ViewHosting.expel() }
    wait(for: [expectation], timeout: 0.1)
}
```

### 6. Testing Sheets and Modals

```swift
func testSheetPresentation() throws {
    let isPresented = Binding<Bool>(wrappedValue: false)
    let sut = ParentView(showSheet: isPresented)

    // Sheet not visible initially
    XCTAssertThrowsError(try sut.inspect().sheet())

    // Trigger sheet
    isPresented.wrappedValue = true

    // Inspect sheet content
    let sheetContent = try sut.inspect().sheet().text()
    XCTAssertEqual(try sheetContent.string(), "Sheet Content")
}
```

### 7. Testing Navigation

```swift
func testNavigationLink() throws {
    let sut = NavigationStack {
        NavigationLink("Go", destination: DetailView())
    }

    // Check link exists
    let link = try sut.inspect().find(ViewType.NavigationLink.self)
    XCTAssertEqual(try link.labelView().text().string(), "Go")

    // Inspect destination
    let destination = try link.view(DetailView.self)
    // ... inspect destination view
}
```

---

## Supported Views (Full)

These have complete inspection support:

| Category | Views |
|----------|-------|
| **Text** | Text, Label, TextField, SecureField, TextEditor |
| **Buttons** | Button, Link, NavigationLink, EditButton |
| **Controls** | Toggle, Slider, Stepper, Picker, DatePicker, ColorPicker |
| **Containers** | HStack, VStack, ZStack, List, ScrollView, Form, Group |
| **Navigation** | NavigationStack, NavigationView, NavigationLink, TabView |
| **Presentation** | Sheet, Alert, ConfirmationDialog, Popover, FullScreenCover |
| **Layout** | Spacer, Divider, GeometryReader, LazyVStack, LazyHStack |
| **Media** | Image, AsyncImage, Color |

---

## Common Pitfalls

### 1. Forgetting `implicitAnyView()`

Swift compiler inserts `AnyView` wrappers. If inspection fails:

```swift
// Instead of:
try sut.inspect().text()

// Try:
try sut.inspect().implicitAnyView().text()
```

### 2. Testing State Without Hosting

@State only works after view is hosted:

```swift
// WRONG - state not initialized
let sut = StatefulView()
try sut.inspect().text()  // Will see initial value, not @State

// RIGHT - use async pattern with ViewHosting
ViewHosting.host(view: sut)
// ... async inspection
```

### 3. Index Mismatch in Containers

Child indices can shift due to compiler-inserted views:

```swift
// Instead of hardcoded indices:
try sut.inspect().vStack().text(2)

// Prefer find():
try sut.inspect().find(text: "Expected Text")
```

### 4. Not Handling Optionals

Some views are conditionally rendered:

```swift
// This throws if condition is false
try sut.inspect().find(ViewType.Text.self)

// Handle gracefully
let textViews = try sut.inspect().findAll(ViewType.Text.self)
XCTAssertFalse(textViews.isEmpty, "Expected at least one text view")
```

### 5. Test Environment Inconsistencies (xcodebuild vs Xcode IDE)

**CRITICAL:** Some ViewInspector patterns work in one test runner but fail in the other due to timing and rendering differences.

#### Problem: Shape Counting

`findAll(ViewType.Shape.self)` returns different counts between test environments due to compiler optimizations and rendering timing.

```swift
// ❌ AVOID - Unreliable across test environments
let rectangles = try view.inspect().findAll(ViewType.Shape.self)
XCTAssertEqual(rectangles.count, 90)  // May be 90 in xcodebuild, 93 in Xcode
```

**Solution:** Count ForEach items directly instead of rendered shapes:

```swift
// ✅ RELIABLE - Tests view structure, not rendering
let grid = try view.inspect().lazyVGrid()
let forEach = try grid.forEach(0)
XCTAssertEqual(forEach.count, 90)
```

#### Problem: Button Label Structure

Buttons with complex labels (HStack, Image + Text) need explicit traversal:

```swift
// ❌ FAILS - Can't get .text() directly from button with HStack label
let button = try view.inspect().find(viewWithAccessibilityIdentifier: "myButton")
let text = try button.text().string()  // Error: found Button<HStack> instead of Text
```

**Solution:** Access the label view's internal structure:

```swift
// ✅ WORKS - Traverse into the button's label
let button = try view.inspect().find(viewWithAccessibilityIdentifier: "myButton")
let hstack = try button.button().labelView().hStack()
let text = try hstack.text(0).string()
```

#### Problem: Sheet/Modal Inspection

ViewInspector's `.sheet()` method doesn't work reliably with custom `InspectableSheet` modifiers across test environments.

```swift
// ❌ UNRELIABLE - May fail in one environment
try button.tap()
let modal = try view.inspect().sheet()
let content = try modal.find(text: "Modal Title")
```

**Solution:** Test modal content directly as a separate view:

```swift
// ✅ RELIABLE - Test modal independently
let modal = TenseExplanationModal(tense: .presente)
let title = try modal.inspect().find(viewWithAccessibilityIdentifier: "modalTitle")
XCTAssertEqual(try title.text().string(), "Presente")

// Separately test that button exists and is tappable
let button = try view.inspect().find(viewWithAccessibilityIdentifier: "showModal")
XCTAssertNoThrow(try button.button())
```

#### Problem: Localization

Tests may run with different locale settings between xcodebuild and Xcode:

```swift
// ❌ BRITTLE - Assumes specific locale
XCTAssertEqual(text, "Ação que acontece agora")  // Fails if running in English
```

**Solution:** Test using the environment's expected locale:

```swift
// ✅ ROBUST - Document which locale tests expect
// Text is localized - test environment uses English
XCTAssertEqual(text, "Action happening now or habitually")
```

Or use locale-independent checks:

```swift
// ✅ LOCALE-AGNOSTIC - Test structure, not specific strings
XCTAssertFalse(text.isEmpty, "Tense hint should display text")
XCTAssertGreaterThan(text.count, 10, "Tense hint should be descriptive")
```

---

## Project-Specific Patterns

### Testing with ViaVereda ViewModels

```swift
func testPracticeView() throws {
    // Create mock dependencies
    let mockRepo = MockCardRepository()
    let viewModel = PracticeSessionViewModel(repository: mockRepo)

    var sut = PracticeView(viewModel: viewModel)

    let exp = sut.on(\.didAppear) { view in
        // Find scene-setting text
        let sceneSetting = try view.find(viewWithAccessibilityIdentifier: "scene-setting")
        XCTAssertFalse(try sceneSetting.text().string().isEmpty)

        // Find input field
        let input = try view.find(ViewType.TextField.self)
        try input.setInput("caiu")

        // Submit
        try view.find(ViewType.Button.self, where: {
            try $0.labelView().text().string() == "Submit"
        }).tap()
    }

    ViewHosting.host(view: sut)
    defer { ViewHosting.expel() }
    wait(for: [exp], timeout: 0.5)
}
```

### Testing Translation Reveal States

```swift
func testTranslationRevealCycles() throws {
    let binding = Binding<Int>(wrappedValue: 0)
    let sut = TranslationRevealView(
        state: binding,
        natural: "Did he fall?",
        literal: "ele = he, caiu = fell"
    )

    // State 0: Hidden
    XCTAssertEqual(try sut.inspect().find(text: "Tap to see translation").string(),
                   "Tap to see translation")

    // Tap to state 1
    try sut.inspect().find(ViewType.Button.self).tap()
    XCTAssertEqual(binding.wrappedValue, 1)

    // State 1: Natural translation visible
    XCTAssertNoThrow(try sut.inspect().find(text: "Did he fall?"))

    // Tap to state 2
    try sut.inspect().find(ViewType.Button.self).tap()
    XCTAssertEqual(binding.wrappedValue, 2)

    // State 2: Literal visible
    XCTAssertNoThrow(try sut.inspect().find(text: "ele = he, caiu = fell"))
}
```

---

## When to Use Simulator Instead

If ViewInspector cannot verify behavior, document it and use manual simulator testing:

1. Complex gesture interactions
2. Keyboard behavior
3. Animation timing
4. System UI integration (share sheets, etc.)

Add a note in the test file:
```swift
// MARK: - Manual Verification Required
// The following behaviors require simulator testing:
// - Keyboard avoidance animation
// - Haptic feedback on submit
```
