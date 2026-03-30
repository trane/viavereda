# ViewInspector: Testing Popups

**Read this when:** Your feature involves testing alerts, sheets, action sheets, popovers, or confirmation dialogs.

**Back to:** [Main ViewInspector Guide](viewinspector-guide.md)

---

## Support Summary

| Popup Type | Native API Works? | Needs Wrapper? |
|------------|-------------------|----------------|
| ConfirmationDialog | **Yes** | No |
| Alert (iOS 15+) | **Yes** | No |
| Alert (older) | No | Yes |
| Sheet | No | Yes |
| FullScreenCover | No | Yes |
| ActionSheet | No | Yes |
| Popover | No | Yes |

---

## ConfirmationDialog (Works Directly)

**No setup required** - ViewInspector fully supports `confirmationDialog`.

```swift
func testConfirmationDialog() throws {
    let showDialog = Binding<Bool>(wrappedValue: true)
    let sut = MyView(showConfirmation: showDialog)

    // Access the dialog
    let dialog = try sut.inspect().confirmationDialog()

    // Check title
    XCTAssertEqual(try dialog.title().string(), "Delete Item?")

    // Find and tap a button
    try dialog.find(ViewType.Button.self, containing: "Delete").tap()

    // Dialog dismissed
    XCTAssertFalse(showDialog.wrappedValue)
}
```

---

## Alert (iOS 15+ Works Directly)

For modern Alert API with `@ViewBuilder` actions:

```swift
func testAlert() throws {
    let showAlert = Binding<Bool>(wrappedValue: true)
    let sut = ContentView(showAlert: showAlert)

    // Access alert
    let alert = try sut.inspect().alert()

    // Check title and message
    XCTAssertEqual(try alert.title().string(), "Error")
    XCTAssertEqual(try alert.message().text().string(), "Something went wrong")

    // Tap dismiss button
    try alert.find(ViewType.Button.self, containing: "OK").tap()
}
```

---

## Sheet (Requires Wrapper)

Sheets need a custom wrapper modifier in your main target.

### Step 1: Add Wrapper to Main Target

```swift
// In your app code (not test target)
import SwiftUI
import ViewInspector

struct InspectableSheet<SheetContent: View>: ViewModifier {
    let isPresented: Binding<Bool>
    let onDismiss: (() -> Void)?
    let content: () -> SheetContent

    func body(content: Content) -> some View {
        content.sheet(isPresented: isPresented, onDismiss: onDismiss) {
            self.content()
        }
    }
}

extension View {
    func inspectableSheet<Content: View>(
        isPresented: Binding<Bool>,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        modifier(InspectableSheet(
            isPresented: isPresented,
            onDismiss: onDismiss,
            content: content
        ))
    }
}
```

### Step 2: Use in Your View

```swift
struct MyView: View {
    @State private var showSheet = false

    var body: some View {
        Button("Show Sheet") { showSheet = true }
            .inspectableSheet(isPresented: $showSheet) {
                Text("Sheet Content")
            }
    }
}
```

### Step 3: Add Protocol Conformance in Tests

```swift
// In test target only
extension InspectableSheet: PopupPresenter { }
```

### Step 4: Test

```swift
func testSheet() throws {
    let showSheet = Binding<Bool>(wrappedValue: false)
    let sut = MyView(/* inject binding if needed */)

    // Sheet not visible
    XCTAssertThrowsError(try sut.inspect().sheet())

    // Show sheet
    showSheet.wrappedValue = true

    // Inspect content
    let sheet = try sut.inspect().sheet()
    XCTAssertEqual(try sheet.text().string(), "Sheet Content")

    // Dismiss
    try sheet.dismiss()
    XCTAssertFalse(showSheet.wrappedValue)
}
```

---

## FullScreenCover (Same Pattern as Sheet)

```swift
// Wrapper
struct InspectableFullScreenCover<CoverContent: View>: ViewModifier {
    let isPresented: Binding<Bool>
    let onDismiss: (() -> Void)?
    let content: () -> CoverContent

    func body(content: Content) -> some View {
        content.fullScreenCover(isPresented: isPresented, onDismiss: onDismiss) {
            self.content()
        }
    }
}

extension View {
    func inspectableFullScreenCover<Content: View>(
        isPresented: Binding<Bool>,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        modifier(InspectableFullScreenCover(
            isPresented: isPresented,
            onDismiss: onDismiss,
            content: content
        ))
    }
}

// Test conformance
extension InspectableFullScreenCover: PopupPresenter { }
```

---

## ActionSheet (Requires Wrapper)

```swift
struct InspectableActionSheet: ViewModifier {
    let isPresented: Binding<Bool>
    let content: () -> ActionSheet

    func body(content: Content) -> some View {
        content.actionSheet(isPresented: isPresented, content: self.content)
    }
}

extension View {
    func inspectableActionSheet(
        isPresented: Binding<Bool>,
        content: @escaping () -> ActionSheet
    ) -> some View {
        modifier(InspectableActionSheet(isPresented: isPresented, content: content))
    }
}

// Test conformance
extension InspectableActionSheet: PopupPresenter { }
```

---

## Item-Based Popups

For popups bound to an optional item instead of a boolean:

```swift
// Wrapper for item-based sheet
struct InspectableItemSheet<Item: Identifiable, SheetContent: View>: ViewModifier {
    let item: Binding<Item?>
    let onDismiss: (() -> Void)?
    let content: (Item) -> SheetContent

    func body(content: Content) -> some View {
        content.sheet(item: item, onDismiss: onDismiss) { item in
            self.content(item)
        }
    }
}

// Test conformance - use ItemPopupPresenter instead
extension InspectableItemSheet: ItemPopupPresenter { }
```

---

## Popover (Requires Wrapper)

```swift
struct InspectablePopover<PopoverContent: View>: ViewModifier {
    let isPresented: Binding<Bool>
    let attachmentAnchor: PopoverAttachmentAnchor
    let arrowEdge: Edge
    let content: () -> PopoverContent

    func body(content: Content) -> some View {
        content.popover(
            isPresented: isPresented,
            attachmentAnchor: attachmentAnchor,
            arrowEdge: arrowEdge
        ) {
            self.content()
        }
    }
}

extension View {
    func inspectablePopover<Content: View>(
        isPresented: Binding<Bool>,
        attachmentAnchor: PopoverAttachmentAnchor = .rect(.bounds),
        arrowEdge: Edge = .top,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        modifier(InspectablePopover(
            isPresented: isPresented,
            attachmentAnchor: attachmentAnchor,
            arrowEdge: arrowEdge,
            content: content
        ))
    }
}

// Test conformance
extension InspectablePopover: PopupPresenter { }
```

---

## Testing Popup Actions

### Tapping Alert/Dialog Buttons

```swift
// By text content
try alert.find(ViewType.Button.self, containing: "Cancel").tap()

// By role (iOS 15+)
try dialog.find(ViewType.Button.self, where: {
    try $0.role() == .destructive
}).tap()
```

### Dismissing Sheets

```swift
// Programmatic dismiss
try sheet.dismiss()

// Or trigger the dismiss callback
// (if using inspectableSheet with onDismiss)
```

### Inspecting Popup Content

```swift
let sheet = try sut.inspect().sheet()

// Find views inside
let title = try sheet.find(text: "Edit Item")
let saveButton = try sheet.find(ViewType.Button.self, containing: "Save")

// Interact
try saveButton.tap()
```

---

## Project Example: Testing Tense Modal

```swift
func testTenseModalPresentation() throws {
    let showModal = Binding<Bool>(wrappedValue: false)
    let sut = ResultView(
        showTenseModal: showModal,
        tense: .preteritoPerfeito
    )

    // Modal not visible initially
    XCTAssertThrowsError(try sut.inspect().sheet())

    // Tap tense label to show modal
    try sut.inspect().find(viewWithAccessibilityIdentifier: "tense-label").tap()

    // Modal should be visible
    XCTAssertTrue(showModal.wrappedValue)

    // Inspect modal content
    let modal = try sut.inspect().sheet()
    XCTAssertNoThrow(try modal.find(text: "Pretérito Perfeito"))
    XCTAssertNoThrow(try modal.find(text: "Ações completas no passado"))

    // Dismiss
    try modal.find(ViewType.Button.self, containing: "Close").tap()
    XCTAssertFalse(showModal.wrappedValue)
}
```

---

## Common Mistakes

### 1. Forgetting Protocol Conformance

```swift
// ERROR: Sheet inspection fails silently
// SOLUTION: Add in test target:
extension InspectableSheet: PopupPresenter { }
```

### 2. Using Native Modifier Instead of Wrapper

```swift
// WRONG - won't be inspectable
.sheet(isPresented: $show) { ... }

// RIGHT - inspectable
.inspectableSheet(isPresented: $show) { ... }
```

### 3. Testing Before Presentation

```swift
// WRONG - throws because sheet not presented
let sheet = try sut.inspect().sheet()

// RIGHT - present first
showSheet.wrappedValue = true
let sheet = try sut.inspect().sheet()
```
