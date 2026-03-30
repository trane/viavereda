# Liquid Glass UX Design

**Date:** 2026-01-02
**Status:** Approved for Implementation

## Overview

This design adds iOS Control Center-style glassmorphism to Via Vereda. Glass surfaces float above vibrant Pelorinho-inspired backgrounds while interactive elements remain solid for clear affordances.

## Background Assets

The app already includes light and dark mode backgrounds:
- `Background_Light.imageset` - Light mode Pelorinho-inspired artwork
- `Background_Dark.imageset` - Dark mode Pelorinho-inspired artwork

These backgrounds drive the visual impact of glass surfaces.

## Material Hierarchy

### Glass Surfaces (Passive Elements)

**Primary Glass** - Cards and containers that display information:
- Home stats card (due cards, streak counter)
- Practice card background
- Settings preset details box
- Navigation bars

Use `.ultraThinMaterial` with subtle Brazilian theme tint.

**Secondary Glass** - Nested elements within glass containers:
- Settings tense tags (when displaying only, not selecting)

Use `.thin` material for more translucency.

### Solid Surfaces (Interactive Elements)

**High-Contrast Interactive** - Elements users tap or type into:
- Start Practice button
- Submit Answer button
- Text input fields
- Tense indicator during active practice

Keep current solid colors (`theme.primary`, `.systemGray5`) for clear tap targets.

## Architecture

### Theme System Extension

Extend the existing `Theme` protocol in `ViaVereda/Design/Theme.swift`:

```swift
protocol Theme {
    // Existing colors...

    // Glass properties
    var primaryGlassMaterial: Material { get }
    var secondaryGlassMaterial: Material { get }
    var glassTint: Color { get }
    var backgroundImage: String { get }
}
```

The `BrazilianTheme` implementation checks `@Environment(\.colorScheme)` and returns appropriate values for light or dark mode.

### Asset Catalog Colors

Create semantic colors in `ViaVeredaApp/Assets.xcassets` with automatic appearance variants:
- `GlassTint` - Warm tint in light mode, cool in dark mode
- `SolidInteractive` - High-contrast button color

These adapt automatically when the user switches appearance modes.

### View Modifiers

Create `ViaVereda/Design/GlassMorphism.swift` with reusable modifiers:

```swift
struct GlassCardModifier: ViewModifier {
    @Environment(\.theme) var theme
    @Environment(\.accessibilityReduceTransparency) var reduceTransparency

    func body(content: Content) -> some View {
        if reduceTransparency {
            content
                .background(theme.secondaryBackground)
                .clipShape(RoundedRectangle(cornerRadius: 16))
        } else {
            content
                .background(theme.primaryGlassMaterial)
                .background(theme.glassTint.opacity(0.2))
                .clipShape(RoundedRectangle(cornerRadius: 16))
        }
    }
}

extension View {
    func glassCard() -> some View {
        modifier(GlassCardModifier())
    }

    func glassTag() -> some View {
        modifier(GlassTagModifier())
    }
}
```

Views call `.glassCard()` instead of `.background(Color(.systemGray6))`.

### Background Component

Create `ViaVereda/Design/BackgroundView.swift`:

```swift
struct BackgroundView: View {
    @Environment(\.theme) var theme
    @Environment(\.colorScheme) var colorScheme

    var body: some View {
        Image(theme.backgroundImage)
            .resizable()
            .aspectRatio(contentMode: .fill)
            .ignoresSafeArea()
    }
}
```

### Root Integration

Update `ViaVereda/ContentView.swift` to layer the background:

```swift
var body: some View {
    ZStack {
        BackgroundView()
        NavigationStack {
            // Existing navigation content
        }
    }
}
```

## Accessibility

### Reduce Transparency

When `@Environment(\.accessibilityReduceTransparency)` is true, glass modifiers render solid backgrounds using `theme.secondaryBackground`. Users who enable Reduce Transparency in Settings see opaque surfaces instead of glass.

### Contrast Ratios

Glass tint darkness adjusts per appearance mode to maintain WCAG AA compliance:
- Light mode: Darker tint ensures 4.5:1 contrast for body text
- Dark mode: Lighter tint ensures same contrast ratio

### VoiceOver

Glass changes only visual presentation. All existing accessibility labels, hints, and identifiers remain unchanged. Screen readers describe the same semantic information.

### Dynamic Type

All text scales with user preferences. Glass effects do not interfere with font size adjustments.

## Implementation Order

1. **Create theme extensions** - Update `Theme.swift` and `BrazilianColors.swift` with glass properties
2. **Build glass modifiers** - Create `GlassMorphism.swift` with view modifiers
3. **Add background view** - Create `BackgroundView.swift`
4. **Integrate background** - Update `ContentView.swift` to show background
5. **Apply glass to views** - Update HomeView, SettingsView, PracticeCardView

## View Changes

Each change replaces one background with a glass modifier:

**HomeView.swift:80** - Stats card
Replace: `.background(Color(.systemGray6))`
With: `.glassCard()`

**SettingsView.swift:127** - Preset details
Replace: `.background(Color(.systemGray6))`
With: `.glassCard()`

**PracticeCardView.swift** - Wrap card content
Add glass container around VStack while keeping tense indicator and button solid.

**SettingsView.swift:182** - Tense tags
Replace: `.background(tagColor(for: tense).opacity(0.15))`
With: `.glassTag()`

## Testing

Build and test on iPhone 15 simulator:
1. Verify glass renders correctly in light mode
2. Switch to dark mode, verify background and tint change
3. Enable Reduce Transparency in Accessibility settings
4. Verify fallback to solid backgrounds
5. Test VoiceOver navigation unchanged
6. Verify Dynamic Type scales correctly

## Benefits

**Visual Impact** - Colorful Pelorinho backgrounds show through glass, creating depth and vibrancy without cluttering the interface.

**Accessibility** - Solid interactive elements maintain clear affordances. Reduce Transparency users see familiar opaque surfaces.

**Maintainability** - Theme system centralizes all appearance logic. Views call simple modifiers like `.glassCard()` instead of inline conditionals.

**Scalability** - Future screens apply glass effects by using existing modifiers. The theme system makes adding new color schemes trivial.
