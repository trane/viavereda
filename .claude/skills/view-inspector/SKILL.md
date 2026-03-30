---
name: view-inspector-testing
description: Write ViewInspector tests for SwiftUI views. Use when writing UI tests, testing SwiftUI components, or working with ViewInspector library. Handles view inspection, gesture testing, popup testing, and style verification.
---

# ViewInspector Testing Guide

**Source:** [ViewInspector 0.10.3](https://github.com/nalexn/ViewInspector)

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

## When to Use ViewInspector vs XCTest

| Use ViewInspector | Use XCTest UI Tests |
|-------------------|---------------------|
| Unit testing view structure | End-to-end user flows |
| Testing @State/@Binding changes | Testing actual rendering |
| Testing view modifiers | Testing animations |
| Testing custom styles | Testing system UI (share sheets) |
| Fast, synchronous tests | Slow, requires simulator |

## Specialized Guides

| Guide | Read When |
|-------|-----------|
| [gestures.md](gestures.md) | Testing tap, long press, drag, swipe, rotation, magnification |
| [popups.md](popups.md) | Testing alerts, sheets, action sheets, popovers, confirmation dialogs |
| [styles.md](styles.md) | Testing custom ButtonStyle, ToggleStyle, LabelStyle, etc. |

## What ViewInspector CANNOT Test

### Completely Unsupported
- Charts, Table (iOS 16+), Gauge, Map/MapKit
- Canvas (requires drawing context)
- Metal/SceneKit views
- TimelineView, ShareLink, PhotosPicker

### Limited Support (Workarounds Required)
- **@GestureState**: Always reads initial value - test callback invocation only
- **Animations/Transitions**: Test before/after states, not animation itself
- **Keyboard/Haptics**: Requires manual simulator testing
- **Context menus**: Partial support - see popups guide

## Core Patterns

### Traversing View Hierarchy

```swift
// Direct path
try sut.inspect().vStack().text(0).string()
try sut.inspect().hStack().button(1).labelView().text().string()

// Skip compiler-inserted AnyView wrappers
try sut.inspect().implicitAnyView().text()
```

### Finding Views Dynamically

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

### Testing User Interactions

```swift
try sut.inspect().find(ViewType.Button.self).tap()
try sut.inspect().find(ViewType.TextField.self).setInput("new text")
try sut.inspect().find(ViewType.Toggle.self).tap()
try sut.inspect().find(ViewType.Slider.self).setValue(0.5)
```

### Testing @Binding (Synchronous)

```swift
func testBindingUpdate() throws {
    let isOn = Binding<Bool>(wrappedValue: false)
    let sut = ToggleView(isOn: isOn)

    XCTAssertFalse(isOn.wrappedValue)
    try sut.inspect().toggle().tap()
    XCTAssertTrue(isOn.wrappedValue)
}
```

### Testing @State/@ObservedObject (Asynchronous)

State requires async inspection because initialization happens during view hosting.

**Step 1: Add inspection hook to your view:**
```swift
struct MyView: View {
    @State private var count = 0
    var didAppear: ((Self) -> Void)?  // Add this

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
        XCTAssertEqual(try view.find(text: "Count: 0").string(), "Count: 0")
        try view.find(ViewType.Button.self).tap()
        XCTAssertEqual(try view.find(text: "Count: 1").string(), "Count: 1")
    }

    ViewHosting.host(view: sut)
    defer { ViewHosting.expel() }
    wait(for: [expectation], timeout: 0.1)
}
```

## Common Pitfalls

### 1. Forgetting implicitAnyView()
```swift
// Instead of: try sut.inspect().text()
// Try: try sut.inspect().implicitAnyView().text()
```

### 2. Testing State Without Hosting
```swift
// WRONG - state not initialized
let sut = StatefulView()
try sut.inspect().text()  // Will see initial value, not @State

// RIGHT - use async pattern with ViewHosting
ViewHosting.host(view: sut)
// ... async inspection
```

### 3. Index Mismatch in Containers
```swift
// Prefer find() over hardcoded indices:
try sut.inspect().find(text: "Expected Text")
// Instead of: try sut.inspect().vStack().text(2)
```

## Test Environment Inconsistencies

**CRITICAL:** Some patterns work in xcodebuild but fail in Xcode IDE (or vice versa).

### Shape Counting - UNRELIABLE
```swift
// Avoid counting shapes - counts differ between environments
let rectangles = try view.inspect().findAll(ViewType.Shape.self)
```

**Solution:** Count ForEach items directly:
```swift
let forEach = try grid.forEach(0)
XCTAssertEqual(forEach.count, 90)
```

### Sheet/Modal Inspection - UNRELIABLE
Test modal content as a separate view instead of inspecting through `.sheet()`.

### Button Label Structure
Buttons with HStack labels need explicit traversal:
```swift
let button = try view.inspect().find(viewWithAccessibilityIdentifier: "myButton")
let hstack = try button.button().labelView().hStack()
let text = try hstack.text(0).string()
```
