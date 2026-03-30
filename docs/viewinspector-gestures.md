# ViewInspector: Testing Gestures

**Read this when:** Your feature involves testing gesture interactions (tap, long press, drag, swipe, rotation, magnification).

**Back to:** [Main ViewInspector Guide](viewinspector-guide.md)

---

## Supported Gestures

| Gesture | Supported | Notes |
|---------|-----------|-------|
| TapGesture | Yes | Full support |
| LongPressGesture | Yes | Full support |
| DragGesture | Yes | Full support |
| MagnificationGesture | Yes | Full support |
| RotationGesture | Yes | Full support |
| ExclusiveGesture | Yes | Composed gesture |
| SequenceGesture | Yes | Composed gesture |
| SimultaneousGesture | Yes | Composed gesture |

---

## Basic Gesture Access

```swift
// Access gesture on a view
let rectangle = try sut.inspect().shape(0)
let gesture = try rectangle.gesture(TapGesture.self)

// Three modifier methods supported:
try view.gesture(TapGesture.self)              // .gesture()
try view.highPriorityGesture(TapGesture.self)  // .highPriorityGesture()
try view.simultaneousGesture(TapGesture.self)  // .simultaneousGesture()
```

---

## Testing Gesture Callbacks

### onChanged Callback

```swift
let gesture = try view.gesture(DragGesture.self)
let value = DragGesture.Value(
    time: Date(),
    location: CGPoint(x: 100, y: 100),
    startLocation: CGPoint(x: 0, y: 0),
    velocity: .zero
)
try gesture.callOnChanged(value: value)
```

### onEnded Callback

```swift
let gesture = try view.gesture(LongPressGesture.self)
let value = LongPressGesture.Value(finished: true)
try gesture.callOnEnded(value: value)
```

### updating Callback

```swift
var state: Bool = false
var transaction = Transaction()
let value = LongPressGesture.Value(finished: true)
try gesture.callUpdating(value: value, state: &state, transaction: &transaction)
```

---

## Gesture Value Types

### TapGesture.Value
```swift
// TapGesture.Value is Void - no value needed
try gesture.callOnEnded(value: ())
```

### LongPressGesture.Value
```swift
let value = LongPressGesture.Value(finished: true)
```

### DragGesture.Value
```swift
let value = DragGesture.Value(
    time: Date(),
    location: CGPoint(x: 100, y: 100),
    startLocation: CGPoint(x: 0, y: 0),
    velocity: CGSize(width: 50, height: 0)
)
```

### MagnificationGesture.Value
```swift
let value: CGFloat = 1.5  // Scale factor
try gesture.callOnChanged(value: value)
```

### RotationGesture.Value
```swift
let value = Angle(degrees: 45)
try gesture.callOnChanged(value: value)
```

---

## Inspecting Gesture Properties

```swift
let gesture = try view.gesture(DragGesture.self).actualGesture()

// DragGesture properties
XCTAssertEqual(gesture.minimumDistance, 20)
XCTAssertEqual(gesture.coordinateSpace, .global)

// LongPressGesture properties
let longPress = try view.gesture(LongPressGesture.self).actualGesture()
XCTAssertEqual(longPress.minimumDuration, 0.5)
XCTAssertEqual(longPress.maximumDistance, 10)
```

---

## Composed Gestures

### SimultaneousGesture

```swift
let simultaneous = try view.gesture(
    SimultaneousGesture<MagnificationGesture, RotationGesture>.self
)

// Access first gesture
let magnification = try simultaneous.first(MagnificationGesture.self)
try magnification.callOnChanged(value: 1.5)

// Access second gesture
let rotation = try simultaneous.second(RotationGesture.self)
try rotation.callOnChanged(value: Angle(degrees: 45))
```

### SequenceGesture

```swift
let sequence = try view.gesture(
    SequenceGesture<LongPressGesture, DragGesture>.self
)

let first = try sequence.first(LongPressGesture.self)
let second = try sequence.second(DragGesture.self)
```

### ExclusiveGesture

```swift
let exclusive = try view.gesture(
    ExclusiveGesture<TapGesture, LongPressGesture>.self
)

let tap = try exclusive.first(TapGesture.self)
let longPress = try exclusive.second(LongPressGesture.self)
```

---

## Gesture Mask

```swift
let mask = try gesture.gestureMask()
XCTAssertEqual(mask, .gesture)  // or .subviews, .all, .none
```

---

## macOS Keyboard Modifiers

```swift
let modifiers = try gesture.gestureModifiers()
XCTAssertEqual(modifiers, [.shift, .control])
```

---

## CRITICAL LIMITATION: @GestureState

**@GestureState properties always read as their initial value during ViewInspector tests.**

The `updating` callback is not actually performing the gesture, so `@GestureState` doesn't update.

```swift
// This won't work as expected:
struct DraggableView: View {
    @GestureState private var dragOffset: CGSize = .zero  // Always .zero in tests!

    var body: some View {
        Circle()
            .offset(dragOffset)
            .gesture(
                DragGesture()
                    .updating($dragOffset) { value, state, _ in
                        state = value.translation
                    }
            )
    }
}

// Workaround: Test the callback invocation, not the state
func testDragGestureCallback() throws {
    var capturedTranslation: CGSize?

    // Create view with callback capture instead of @GestureState
    let sut = TestableDraggableView { translation in
        capturedTranslation = translation
    }

    let gesture = try sut.inspect().circle().gesture(DragGesture.self)
    let value = DragGesture.Value(/* ... */)
    try gesture.callOnChanged(value: value)

    XCTAssertEqual(capturedTranslation, value.translation)
}
```

---

## Project Example: Testing Swipe-to-Dismiss

```swift
func testSwipeToDismiss() throws {
    let isPresented = Binding<Bool>(wrappedValue: true)
    let sut = SwipeableCard(isPresented: isPresented)

    // Find the drag gesture
    let gesture = try sut.inspect().find(ViewType.VStack.self)
        .gesture(DragGesture.self)

    // Simulate swipe down
    let swipeValue = DragGesture.Value(
        time: Date(),
        location: CGPoint(x: 0, y: 300),
        startLocation: CGPoint(x: 0, y: 0),
        velocity: CGSize(width: 0, height: 500)
    )

    try gesture.callOnEnded(value: swipeValue)

    // Card should be dismissed
    XCTAssertFalse(isPresented.wrappedValue)
}
```
