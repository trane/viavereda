# EN-to-PT Combined Meanings UX Design

## Problem Statement

When practicing English-to-Portuguese vocabulary, some Portuguese words have multiple English meanings that map to the same Portuguese answer. After fixing the issue where users were asked to type the same Portuguese answer multiple times, we now combine all English meanings into a single prompt (e.g., "anatomy / language / geography" for "a lingua").

However, this combined display of multiple English meanings separated by slashes doesn't look visually appealing and may not provide the best learning experience. The current approach is functional but lacks elegance and doesn't leverage the app's existing design system effectively.

## Current Behavior

### Data Context
A Portuguese word like "a lingua" has multiple meanings:
- "tongue" (anatomy context)
- "language" (linguistics context)
- "tongue" (geography context, e.g., land formation)

All map to the same Portuguese answer: "a lingua"

### Current Display (After Fix)
```
┌─────────────────────────────────────────┐
│                                         │
│              [A2]                       │
│                                         │
│     tongue / language / tongue          │
│                                         │
│         Type the Portuguese             │
│                                         │
│   ┌─────────────────────────────────┐   │
│   │                                 │   │
│   └─────────────────────────────────┘   │
│                                         │
│   ┌─────────────────────────────────┐   │
│   │           Submit                │   │
│   └─────────────────────────────────┘   │
│                                         │
└─────────────────────────────────────────┘
```

**Issues with current display:**
- Slash-separated text looks plain and unstructured
- "tongue" appears twice, which is visually redundant
- No indication that these represent different contexts
- Doesn't match the polished glass-tag design used elsewhere in the app

## Design Principles

Based on existing UI patterns in the app:
1. **Glass morphism** - `.glassTag()` modifier creates capsule-shaped translucent pills
2. **Context tags** - Used in PT-to-EN multi-context cards to show category labels
3. **Vertical stacking** - CompletedContextsView stacks items vertically with icons
4. **Progressive disclosure** - Touch-to-reveal patterns for examples

## UX Options

### Option A: Horizontal Context Pills (Deduplicated)

Display unique English translations as horizontal glass pills, deduplicating identical values.

```
┌─────────────────────────────────────────────────────────────┐
│                                                             │
│  ┌────┐                                                     │
│  │ A2 │                                                     │
│  └────┘                                                     │
│                                                             │
│           ┌──────────┐  ┌────────────┐                      │
│           │  tongue  │  │  language  │                      │
│           └──────────┘  └────────────┘                      │
│                                                             │
│                                                             │
│           ┌─────────────────────────────────────┐           │
│           │  Type your answer...                │           │
│           └─────────────────────────────────────┘           │
│                                                             │
│           ┌─────────────────────────────────────┐           │
│           │              Submit                 │           │
│           └─────────────────────────────────────┘           │
│                                                             │
└─────────────────────────────────────────────────────────────┘
```

**Implementation:**
```swift
// Deduplicate English translations before display
let uniqueTranslations = Array(Set(contexts.map(\.displayTranslation)))

// Display as horizontal pills
HStack(spacing: 8) {
    ForEach(uniqueTranslations, id: \.self) { translation in
        Text(translation)
            .font(.title2.weight(.semibold))
            .foregroundStyle(theme.text)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .glassTag()
    }
}
```

**Pros:**
- Clean, pill-based design matches existing UI patterns
- Deduplication removes visual redundancy ("tongue" appears once)
- Horizontal layout works well for 2-3 items
- Uses existing `.glassTag()` modifier

**Cons:**
- Loses context information (which "tongue" is anatomy vs geography?)
- May wrap awkwardly on narrow screens with many meanings
- User doesn't learn contextual distinctions

---

### Option B: Stacked Cards with Context Labels

Display each meaning on its own line with context labels, showing the relationship between English meaning and usage context.

```
┌─────────────────────────────────────────────────────────────┐
│                                                             │
│  ┌────┐                                                     │
│  │ A2 │                                                     │
│  └────┘                                                     │
│                                                             │
│     ┌─────────────────────────────────────────────┐         │
│     │  ┌──────────┐                               │         │
│     │  │ anatomy  │   tongue                      │         │
│     │  └──────────┘                               │         │
│     ├─────────────────────────────────────────────┤         │
│     │  ┌─────────────┐                            │         │
│     │  │ linguistics │   language                 │         │
│     │  └─────────────┘                            │         │
│     ├─────────────────────────────────────────────┤         │
│     │  ┌───────────┐                              │         │
│     │  │ geography │   tongue                     │         │
│     │  └───────────┘                              │         │
│     └─────────────────────────────────────────────┘         │
│                                                             │
│           ┌─────────────────────────────────────┐           │
│           │  Type your answer...                │           │
│           └─────────────────────────────────────┘           │
│                                                             │
│           ┌─────────────────────────────────────┐           │
│           │              Submit                 │           │
│           └─────────────────────────────────────┘           │
│                                                             │
└─────────────────────────────────────────────────────────────┘
```

**Implementation:**
```swift
VStack(spacing: 0) {
    ForEach(contexts) { context in
        HStack {
            Text(context.context)
                .font(.caption.weight(.medium))
                .foregroundStyle(theme.primary)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .glassTag()

            Text(context.displayTranslation)
                .font(.title3.weight(.semibold))
                .foregroundStyle(theme.text)

            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)

        if context.id != contexts.last?.id {
            Divider()
                .background(theme.secondaryText.opacity(0.2))
        }
    }
}
.background(theme.secondaryGlassMaterial)
.clipShape(RoundedRectangle(cornerRadius: 12))
```

**Pros:**
- Shows full context information (anatomy vs geography)
- Clear visual hierarchy: context tag + translation
- Consistent with CompletedContextsView design pattern
- Educational: user learns that "tongue" has multiple contexts

**Cons:**
- Takes more vertical space
- May feel heavy for simple 2-meaning cases
- Repeated "tongue" still visible (though contextualized)

---

### Option C: Primary Meaning with Context Chips Below

Feature one "primary" translation prominently, with smaller context chips below showing all the contexts this word covers.

```
┌─────────────────────────────────────────────────────────────┐
│                                                             │
│  ┌────┐                                                     │
│  │ A2 │                                                     │
│  └────┘                                                     │
│                                                             │
│                      tongue                                 │
│                                                             │
│        ┌──────────┐ ┌─────────────┐ ┌───────────┐           │
│        │ anatomy  │ │ linguistics │ │ geography │           │
│        └──────────┘ └─────────────┘ └───────────┘           │
│                                                             │
│            also: language (linguistics)                     │
│                                                             │
│           ┌─────────────────────────────────────┐           │
│           │  Type your answer...                │           │
│           └─────────────────────────────────────┘           │
│                                                             │
│           ┌─────────────────────────────────────┐           │
│           │              Submit                 │           │
│           └─────────────────────────────────────┘           │
│                                                             │
└─────────────────────────────────────────────────────────────┘
```

**Implementation:**
```swift
VStack(spacing: 12) {
    // Primary translation (most common or first)
    Text(primaryTranslation)
        .font(.largeTitle.weight(.bold))
        .foregroundStyle(theme.text)

    // Context chips
    FlowLayout(spacing: 8) {
        ForEach(contexts) { context in
            Text(context.context)
                .font(.caption.weight(.medium))
                .foregroundStyle(theme.primary)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .glassTag()
        }
    }

    // Secondary translations (if different from primary)
    if !otherTranslations.isEmpty {
        Text("also: \(otherTranslations.joined(separator: ", "))")
            .font(.subheadline)
            .foregroundStyle(theme.secondaryText)
    }
}
```

**Pros:**
- Bold focal point (primary meaning) for quick comprehension
- Context chips show breadth without overwhelming
- Secondary meanings de-emphasized but present
- Compact vertical footprint

**Cons:**
- "Primary" translation choice is arbitrary (which meaning is primary?)
- "also:" text pattern may feel like an afterthought
- Mixed visual treatment (bold + chips + italic) may feel busy

---

### Option D: Collapsible Accordion (Progressive Disclosure)

Show a summary by default with the option to expand for full context details.

```
┌─────────────────────────────────────────────────────────────┐
│  Collapsed State:                                           │
│                                                             │
│  ┌────┐                                                     │
│  │ A2 │                                                     │
│  └────┘                                                     │
│                                                             │
│                   tongue / language                         │
│                                                             │
│               ┌─────────────────────────┐                   │
│               │  3 contexts  ▼          │                   │
│               └─────────────────────────┘                   │
│                                                             │
└─────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────┐
│  Expanded State:                                            │
│                                                             │
│  ┌────┐                                                     │
│  │ A2 │                                                     │
│  └────┘                                                     │
│                                                             │
│                   tongue / language                         │
│                                                             │
│               ┌─────────────────────────┐                   │
│               │  3 contexts  ▲          │                   │
│               └─────────────────────────┘                   │
│                                                             │
│     ┌─────────────────────────────────────────────┐         │
│     │  anatomy      →  tongue                     │         │
│     │  linguistics  →  language                   │         │
│     │  geography    →  tongue                     │         │
│     └─────────────────────────────────────────────┘         │
│                                                             │
└─────────────────────────────────────────────────────────────┘
```

**Implementation:**
```swift
VStack(spacing: 12) {
    // Summary (deduplicated)
    Text(uniqueTranslations.joined(separator: " / "))
        .font(.largeTitle.weight(.bold))
        .foregroundStyle(theme.text)

    // Expandable context section
    DisclosureGroup(isExpanded: $showContexts) {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(contexts) { context in
                HStack {
                    Text(context.context)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(theme.primary)
                        .frame(width: 80, alignment: .leading)

                    Image(systemName: "arrow.right")
                        .font(.caption)
                        .foregroundStyle(theme.secondaryText)

                    Text(context.displayTranslation)
                        .font(.subheadline)
                        .foregroundStyle(theme.text)
                }
            }
        }
        .padding()
        .background(theme.secondaryBackground.opacity(0.3))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    } label: {
        Text("\(contexts.count) contexts")
            .font(.caption.weight(.medium))
            .foregroundStyle(theme.secondaryText)
    }
}
```

**Pros:**
- Clean default state for quick practice
- Full details available on demand
- Matches existing touch-to-reveal pattern (examples)
- User controls information density

**Cons:**
- Extra tap required to see contexts
- May feel like hiding useful information
- Adds interaction complexity to a simple flow

---

### Option E: Visual Grouping with Semantic Clusters

Group meanings semantically, showing related translations together.

```
┌─────────────────────────────────────────────────────────────┐
│                                                             │
│  ┌────┐                                                     │
│  │ A2 │                                                     │
│  └────┘                                                     │
│                                                             │
│  ┌───────────────────────────────────────────────────────┐  │
│  │  Physical:                                            │  │
│  │  ┌────────────────────────────────────────────────┐   │  │
│  │  │  tongue                                        │   │  │
│  │  │  ┌──────────┐  ┌───────────┐                   │   │  │
│  │  │  │ anatomy  │  │ geography │                   │   │  │
│  │  │  └──────────┘  └───────────┘                   │   │  │
│  │  └────────────────────────────────────────────────┘   │  │
│  └───────────────────────────────────────────────────────┘  │
│                                                             │
│  ┌───────────────────────────────────────────────────────┐  │
│  │  Abstract:                                            │  │
│  │  ┌────────────────────────────────────────────────┐   │  │
│  │  │  language                                      │   │  │
│  │  │  ┌─────────────┐                               │   │  │
│  │  │  │ linguistics │                               │   │  │
│  │  │  └─────────────┘                               │   │  │
│  │  └────────────────────────────────────────────────┘   │  │
│  └───────────────────────────────────────────────────────┘  │
│                                                             │
│           ┌─────────────────────────────────────┐           │
│           │  Type your answer...                │           │
│           └─────────────────────────────────────┘           │
│                                                             │
└─────────────────────────────────────────────────────────────┘
```

**Pros:**
- Clear semantic organization
- Helps learners understand meaning relationships
- Visually groups related contexts

**Cons:**
- Requires semantic categorization logic (complex)
- Very heavy for simple cases
- May be overkill for vocabulary practice
- Category labels ("Physical", "Abstract") may not always apply

---

## Comparison Matrix

| Criterion                    | Option A | Option B | Option C | Option D | Option E |
|-----------------------------|----------|----------|----------|----------|----------|
| Visual simplicity           | High     | Medium   | Medium   | High     | Low      |
| Shows context info          | No       | Yes      | Yes      | Optional | Yes      |
| Handles deduplication       | Yes      | No       | Partial  | Yes      | Yes      |
| Matches existing patterns   | Yes      | Yes      | Partial  | Yes      | No       |
| Vertical space usage        | Low      | High     | Medium   | Low      | High     |
| Implementation complexity   | Low      | Medium   | Medium   | Medium   | High     |
| Educational value           | Low      | High     | Medium   | Medium   | High     |

## Recommendation

**Primary Recommendation: Option A (Horizontal Context Pills)** for simplicity and consistency with the existing design system.

**Alternative: Option B (Stacked Cards)** if the team prioritizes showing contextual information during EN-to-PT practice.

### Rationale

1. **Option A** solves the immediate visual problem (ugly slash-separated text) with minimal complexity
2. Deduplication removes redundant "tongue / tongue" displays
3. Glass pills match the app's established visual language
4. For EN-to-PT practice, the context is arguably less important than for PT-to-EN (user just needs to recall the Portuguese word)
5. Context details can be shown after the answer is revealed, similar to how PT-to-EN shows examples after

### Hybrid Approach

Consider combining Options A and B:
- **During typing:** Show Option A (clean, deduplicated pills)
- **After reveal:** Show Option B (full context breakdown) so users learn the nuances

```
┌─────────────────────────────────────────────────────────────┐
│  BEFORE ANSWER (Option A style):                            │
│                                                             │
│           ┌──────────┐  ┌────────────┐                      │
│           │  tongue  │  │  language  │                      │
│           └──────────┘  └────────────┘                      │
│                                                             │
└─────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────┐
│  AFTER ANSWER (Option B style):                             │
│                                                             │
│                    a lingua  ✓                              │
│                                                             │
│     ┌─────────────────────────────────────────────┐         │
│     │  ┌──────────┐   tongue                      │         │
│     │  │ anatomy  │   body part in your mouth     │         │
│     │  └──────────┘                               │         │
│     ├─────────────────────────────────────────────┤         │
│     │  ┌─────────────┐   language                 │         │
│     │  │ linguistics │   system of communication  │         │
│     │  └─────────────┘                            │         │
│     ├─────────────────────────────────────────────┤         │
│     │  ┌───────────┐   tongue                     │         │
│     │  │ geography │   narrow strip of land       │         │
│     │  └───────────┘                              │         │
│     └─────────────────────────────────────────────┘         │
│                                                             │
└─────────────────────────────────────────────────────────────┘
```

## Implementation Notes

### Deduplication Logic

```swift
extension Array where Element == ContextMeaning {
    /// Returns unique display translations while preserving order
    var uniqueDisplayTranslations: [String] {
        var seen = Set<String>()
        return compactMap { context in
            let translation = context.displayTranslation.lowercased()
            if seen.contains(translation) {
                return nil
            }
            seen.insert(translation)
            return context.displayTranslation
        }
    }
}
```

### FlowLayout for Dynamic Wrapping

If meanings don't fit horizontally, consider a flow layout that wraps:

```swift
// Use Layout protocol (iOS 16+) for flexible wrapping
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        // Calculate wrapped size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        // Place with wrapping
    }
}
```

## Open Questions

1. **Should we deduplicate at data pipeline level or runtime?**
   - Pipeline: Cleaner data, but loses context tracking
   - Runtime: More flexible, preserves all data

2. **How many meanings before we truncate/collapse?**
   - 2-3: Show all as pills
   - 4+: Consider collapsible or "show more"

3. **Should context tags be tappable for more info?**
   - Could show example sentences per context

4. **How does this affect spaced repetition tracking?**
   - If we combine contexts, do we track learning per-context or per-word?

---

## Decisions

*Decided: 2026-01-20*

### D1: Implementation Approach - Option A + Hybrid Post-Reveal

**Decision:** Implement Option A (horizontal glass pills with deduplication) for the typing phase, plus a simplified post-reveal breakdown showing context details.

**Rationale:**
- Option A solves the immediate visual problem with minimal complexity
- Matches existing `.glassTag()` design patterns used throughout the app
- For EN-to-PT practice, the user just needs to recall the Portuguese word - context is secondary during typing
- Post-reveal breakdown provides educational value without cluttering the practice flow

### D2: Deduplication at Runtime (Not Pipeline)

**Decision:** Deduplicate English translations at runtime in the view layer.

**Rationale:**
- Preserves all data in `VocabCard.meanings` for other use cases (PT-to-EN still needs contexts)
- More flexible - UI can choose when/how to deduplicate
- Existing `VocabMeaning.normalizedTranslation` already provides the deduplication key
- No data pipeline changes required

### D3: Truncation Threshold

**Decision:** Show all meanings as pills if 3 or fewer unique translations. If 4+, show first 2 pills + "N more..." button that expands inline.

**Rationale:**
- 2-3 pills fit comfortably on most screens horizontally
- 4+ meanings are rare but need graceful handling
- Inline expansion keeps flow simple (no modal/accordion complexity)
- Threshold can be adjusted via constant if needed

### D4: Context Tags NOT Tappable

**Decision:** Context tags are display-only - no tap interaction to show more info.

**Rationale:**
- Keeps implementation simple for initial release
- Example sentences already available via post-reveal
- Can add tap-to-expand in future iteration if users request it
- Avoids cluttering the focused practice flow

### D5: Spaced Repetition Tracking - Per Word

**Decision:** Spaced repetition tracks learning at the **word level** (VocabCard), not per-context.

**Rationale:**
- Existing `VocabProgressTracker` already tracks by word ID
- Combining contexts doesn't change the learning unit - user is learning "a lingua" regardless of context
- Per-context tracking would dramatically increase complexity and data storage
- If user knows "tongue" -> "a lingua", they know the word even if they haven't seen every context

---

*Document created: 2026-01-20*
*Status: Decisions finalized - ready for implementation*
*Related files:*
- `ViaVeredaApp/Sources/Features/Practice/VocabCardView.swift`
- `ViaVeredaApp/Sources/Features/Practice/MultiContextVocabCardView.swift`
- `Packages/ViaVeredaUI/Sources/Components/GlassMorphism.swift`
*Related ideas:*
- `docs/ideas/2026-01-20-same-translation-multiple-contexts.md`
