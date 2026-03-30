# ViewInspector: Testing Styles

**Read this when:** Your feature involves testing custom ButtonStyle, ToggleStyle, LabelStyle, ProgressViewStyle, or GroupBoxStyle.

**Back to:** [Main ViewInspector Guide](viewinspector-guide.md)

---

## Supported Style Types

| Style Protocol | Support Level |
|----------------|---------------|
| ButtonStyle | Full |
| PrimitiveButtonStyle | Full |
| ToggleStyle | Full |
| LabelStyle | Full |
| ProgressViewStyle | Full |
| GroupBoxStyle | Full |
| Custom style protocols | Partial (requires setup) |

---

## ButtonStyle

Test button appearance in different states:

```swift
struct MyButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding()
            .background(configuration.isPressed ? Color.gray : Color.blue)
            .blur(radius: configuration.isPressed ? 5 : 0)
    }
}

// Test
func testButtonStyle() throws {
    let style = MyButtonStyle()

    // Test normal state
    let normalView = try style.inspect(isPressed: false)
    XCTAssertEqual(try normalView.blur().radius, 0)

    // Test pressed state
    let pressedView = try style.inspect(isPressed: true)
    XCTAssertEqual(try pressedView.blur().radius, 5)
}
```

---

## PrimitiveButtonStyle

For styles that control when the button triggers:

```swift
struct DelayedButtonStyle: PrimitiveButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .onTapGesture {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    configuration.trigger()
                }
            }
    }
}

// Test trigger behavior
func testPrimitiveButtonStyle() throws {
    var triggered = false

    let config = PrimitiveButtonStyleConfiguration {
        triggered = true
    }

    let style = DelayedButtonStyle()
    let view = try style.inspect(configuration: config)

    // Simulate tap
    try view.callOnTapGesture()

    // Note: You may need to wait for async trigger
    // or refactor style to be synchronous for testing
}
```

---

## ToggleStyle

Test toggle appearance based on isOn state:

```swift
struct CustomToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack {
            configuration.label
                .blur(radius: configuration.isOn ? 5 : 0)
            Spacer()
            Circle()
                .fill(configuration.isOn ? Color.green : Color.red)
                .frame(width: 30, height: 30)
                .onTapGesture {
                    configuration.isOn.toggle()
                }
        }
    }
}

// Test
func testToggleStyle() throws {
    let style = CustomToggleStyle()

    // Test off state
    let offView = try style.inspect(isOn: false)
    let offLabel = try offView.styleConfigurationLabel()
    XCTAssertEqual(try offLabel.blur().radius, 0)
    let offCircle = try offView.find(ViewType.Circle.self)
    // Check fill color...

    // Test on state
    let onView = try style.inspect(isOn: true)
    let onLabel = try onView.styleConfigurationLabel()
    XCTAssertEqual(try onLabel.blur().radius, 5)
}
```

---

## LabelStyle

Access label title and icon:

```swift
struct CustomLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack {
            configuration.icon
                .foregroundColor(.blue)
            configuration.title
                .font(.caption)
        }
    }
}

// Test
func testLabelStyle() throws {
    let style = CustomLabelStyle()
    let view = try style.inspect()

    // Access configuration elements
    let icon = try view.vStack().styleConfigurationIcon(0)
    XCTAssertEqual(try icon.foregroundColor(), .blue)

    let title = try view.vStack().styleConfigurationTitle(1)
    XCTAssertEqual(try title.font(), .caption)
}
```

---

## ProgressViewStyle

Test with different completion states:

```swift
struct CustomProgressStyle: ProgressViewStyle {
    func makeBody(configuration: Configuration) -> some View {
        let fraction = configuration.fractionCompleted ?? 0

        VStack {
            configuration.label
            GeometryReader { geo in
                Rectangle()
                    .fill(Color.blue)
                    .frame(width: geo.size.width * fraction)
            }
            .frame(height: 10)
        }
    }
}

// Test
func testProgressStyle() throws {
    let style = CustomProgressStyle()

    // Test 0% complete
    let emptyView = try style.inspect(fractionCompleted: 0)
    // Verify empty state...

    // Test 50% complete
    let halfView = try style.inspect(fractionCompleted: 0.5)
    // Verify half state...

    // Test 100% complete
    let fullView = try style.inspect(fractionCompleted: 1.0)
    // Verify full state...

    // Test indeterminate (nil)
    let indeterminateView = try style.inspect(fractionCompleted: nil)
    // Verify indeterminate state...
}
```

---

## GroupBoxStyle

Access label and content:

```swift
struct CustomGroupBoxStyle: GroupBoxStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading) {
            configuration.label
                .font(.headline)
            Divider()
            configuration.content
                .padding(.top, 8)
        }
        .padding()
        .background(Color.gray.opacity(0.1))
    }
}

// Test
func testGroupBoxStyle() throws {
    let style = CustomGroupBoxStyle()
    let view = try style.inspect()

    let label = try view.vStack().styleConfigurationLabel(0)
    XCTAssertEqual(try label.font(), .headline)

    let content = try view.vStack().styleConfigurationContent(2)
    XCTAssertEqual(try content.padding(.top), 8)
}
```

---

## Accessing Style Configuration Elements

| Method | Use For |
|--------|---------|
| `styleConfigurationLabel()` | Toggle, GroupBox, ProgressView labels |
| `styleConfigurationTitle()` | Label title |
| `styleConfigurationIcon()` | Label icon |
| `styleConfigurationContent()` | GroupBox content |

---

## Custom Style Protocols

For your own style protocols:

```swift
// 1. Define your style protocol
protocol CardStyle {
    associatedtype Body: View
    func makeBody(configuration: CardStyleConfiguration) -> Body
}

struct CardStyleConfiguration {
    let title: String
    let isHighlighted: Bool
}

// 2. Create environment key
struct CardStyleKey: EnvironmentKey {
    static let defaultValue: any CardStyle = DefaultCardStyle()
}

extension EnvironmentValues {
    var cardStyle: any CardStyle {
        get { self[CardStyleKey.self] }
        set { self[CardStyleKey.self] = newValue }
    }
}

// 3. Apply via modifier
extension View {
    func cardStyle<S: CardStyle>(_ style: S) -> some View {
        environment(\.cardStyle, style)
    }
}

// 4. Test using customStyle()
func testCustomCardStyle() throws {
    let style = HighlightedCardStyle()
    let config = CardStyleConfiguration(title: "Test", isHighlighted: true)

    // Use customStyle for custom protocols
    let view = try style.makeBody(configuration: config).inspect()
    // ... inspect the view
}
```

---

## Styles with State

For styles that have internal state, use async inspection:

```swift
struct AnimatedButtonStyle: ButtonStyle {
    @State private var scale: CGFloat = 1.0

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(scale)
            .onChange(of: configuration.isPressed) { pressed in
                withAnimation {
                    scale = pressed ? 0.95 : 1.0
                }
            }
    }
}

// Test requires ViewHosting for state
func testAnimatedButtonStyle() throws {
    var style = AnimatedButtonStyle()

    // For stateful styles, you need to host the view
    // and use async inspection patterns
    // See main guide for ViewHosting.host() usage
}
```

---

## Project Example: Testing Custom Card Style

```swift
// Style definition
struct ViaVeredaCardStyle: ViewModifier {
    let isCorrect: Bool?

    func body(content: Content) -> some View {
        content
            .padding()
            .background(backgroundColor)
            .cornerRadius(12)
            .shadow(radius: isCorrect == nil ? 2 : 0)
    }

    private var backgroundColor: Color {
        switch isCorrect {
        case true: return Color.green.opacity(0.2)
        case false: return Color.red.opacity(0.2)
        case nil: return Color.white
        }
    }
}

// Test
func testCardStyleStates() throws {
    // Neutral state
    let neutralCard = Text("Test").modifier(ViaVeredaCardStyle(isCorrect: nil))
    let neutralView = try neutralCard.inspect()
    XCTAssertEqual(try neutralView.shadow().radius, 2)

    // Correct state
    let correctCard = Text("Test").modifier(ViaVeredaCardStyle(isCorrect: true))
    let correctView = try correctCard.inspect()
    XCTAssertEqual(try correctView.shadow().radius, 0)

    // Incorrect state
    let incorrectCard = Text("Test").modifier(ViaVeredaCardStyle(isCorrect: false))
    let incorrectView = try incorrectCard.inspect()
    XCTAssertEqual(try incorrectView.shadow().radius, 0)
}
```

---

## Limitations

1. **Animation state**: Can't verify mid-animation values
2. **Environment dependencies**: Styles reading from environment need proper setup
3. **Custom protocols**: Require manual inspection setup
4. **Private Apple styles**: Cannot inspect system-provided style internals
