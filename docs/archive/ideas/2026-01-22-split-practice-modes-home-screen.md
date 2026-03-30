# Split Practice Modes: Home Screen Redesign

**Goal:** Separate conjugation and vocabulary practice into distinct, visible pathways with independent progress tracking, while maintaining a one-tap-to-practice experience.

**Date:** 2026-01-22

---

## Context

### Current State

The home screen has a single stats card, a text indicator showing the recommended session type ("10 conjugation cards due"), a hidden "Switch to vocabulary" button (only visible when both types have due cards), and one green "Praticar" button.

```
+------------------------------------------+
|  Via Vereda                         [gear]|
|                                          |
|                                          |
|         +----------------------------+   |
|         |  10        1        0%     |   |
|         | cartoes  dias     dominado |   |
|         | pendentes seguidos         |   |
|         +----------------------------+   |
|                                          |
|         10 Vocabulary cards due          |
|                                          |
|  [========== Praticar ===========]       |
|                                          |
+------------------------------------------+
```

### Problems with Current Design

1. **Hidden information** - User can't see both due counts at once
2. **Extra tap to switch** - "Switch to vocabulary" requires discovery
3. **No per-category progress** - Mastery is a single combined number
4. **No visual distinction** - Both modes look identical
5. **Ambiguous stats** - "cartoes pendentes" doesn't specify which type

### Design Principles (from research)

- **One-tap to practice** - Reducing steps between app launch and practice is the most impactful UX decision for daily retention (Forrester: -35% 30-day churn)
- **Both options always visible** - Users should see all available actions and their urgency at a glance
- **Per-category progress** - Apple Fitness rings pattern proves that per-activity progress visualization drives habit formation
- **Thumb-zone primary CTA** - 56pt height button in lower-center (current button is already correct)
- **Glass morphism** - Maintain the existing `.glassCard()` aesthetic that fits the Brazilian art background
- **iOS 26 capabilities** - Leverage Liquid Glass, `Gauge`, `.navigationTransition(.zoom)`, `@Namespace` matched geometry

---

## Design A: Dual Practice Cards

Two stacked, independently tappable glass cards - one per practice mode. Each card is both informational (shows progress) and actionable (tap to start). Inspired by Apple Shortcuts and Apple Health favorites.

### Layout

```
+------------------------------------------+
|  Via Vereda                         [gear]|
|                                          |
|      5 dias seguidos                     |
|                                          |
|  +--------------------------------------+|
|  |                                      ||
|  |  [=====]   Conjugations              ||
|  |  [ 72% ]   12 cards due              ||
|  |  [=====]                    [>]      ||
|  |                                      ||
|  +--------------------------------------+|
|                                          |
|  +--------------------------------------+|
|  |                                      ||
|  |  [=====]   Vocabulary                ||
|  |  [ 48% ]   8 cards due              ||
|  |  [=====]                    [>]      ||
|  |                                      ||
|  +--------------------------------------+|
|                                          |
+------------------------------------------+
```

### Card Detail (each card)

```
+--------------------------------------+
|                                      |
|  +---------+                         |
|  |  ╭───╮  |   Conjugations          |
|  |  │72%│  |   12 cards due          |
|  |  ╰───╯  |   A1-A2 level           |
|  +---------+                         |
|              [Praticar  ->]           |
+--------------------------------------+
```

### State Transitions

```
[App Launch]
     │
     ▼
[Home: Both cards visible]
     │
     ├── Tap Conjugation Card ──► [Practice Session: Conjugation]
     │                                      │
     │                                      ▼
     │                              [Session Complete]
     │                                      │
     │                                      ▼
     │                              [Pop to Home, stats refresh]
     │
     └── Tap Vocabulary Card ──► [Practice Session: Vocabulary]
                                            │
                                            ▼
                                    [Session Complete]
                                            │
                                            ▼
                                    [Pop to Home, stats refresh]
```

### Empty / Edge States

```
When only conjugations have due cards:
+--------------------------------------+
|  [=====]   Conjugations              |
|  [ 72% ]   12 cards due             |  <-- Full color, tappable
|  [=====]                    [>]      |
+--------------------------------------+
+--------------------------------------+
|  [=====]   Vocabulary                |
|  [ 48% ]   All caught up!           |  <-- Muted, still tappable
|  [=====]   Next review tomorrow     |  <-- (starts new cards)
+--------------------------------------+

When neither has due cards:
+--------------------------------------+
|  [=====]   Conjugations              |
|  [100%]    All caught up!            |  <-- Celebration state
|  [=====]   Next review in 2h        |
+--------------------------------------+
+--------------------------------------+
|  [=====]   Vocabulary                |
|  [100%]    All caught up!            |  <-- Celebration state
|  [=====]   Next review in 4h        |
+--------------------------------------+
```

### iOS 26 Enhancement: Zoom Transition

```swift
@Namespace private var namespace

// Each card uses matchedTransitionSource
ConjugationCard()
    .matchedTransitionSource(id: "conjugation", in: namespace)

// Practice view uses zoom transition
PracticeSessionView(cards: cards)
    .navigationTransition(.zoom(sourceID: "conjugation", in: namespace))
```

### Assumptions

- Users want to see progress for both modes without switching
- Two cards fit comfortably on iPhone screen without scrolling (verified: 2 cards at ~120pt height + stats + nav = ~480pt, fits 812pt+ screens)
- The circular gauge (SwiftUI `Gauge`) is available and performant on iOS 17+
- Users understand that tapping a card starts practice (affordance via chevron + "Praticar" label)
- Glass card styling works over the painted background (already proven in current app)

### Pros

- Both modes always visible with independent stats
- True one-tap to start either mode
- Familiar iOS pattern (Shortcuts, Health app)
- Each card is a self-contained information unit
- Natural zoom transition to practice (iOS 26)
- Scales to 3+ modes later (add a card)
- No hidden state or toggle buttons

### Cons

- Takes more vertical space than current design
- Two CTAs may cause decision paralysis for new users
- Slightly more complex view hierarchy
- Progress rings require calculating per-type mastery (new HomeViewModel logic)
- Less prominent streak display (moved to header rather than stats card)

---

## Design B: Activity Rings + Smart Start

Apple Fitness-inspired dual rings at the top showing per-category mastery, with a single prominent "Start Practice" button that auto-selects the most urgent type. A subtle segmented picker allows override. Preserves the current one-button flow while adding visual progress.

### Layout

```
+------------------------------------------+
|  Via Vereda                         [gear]|
|                                          |
|           ╭─────────────────╮            |
|           │   ╭─────────╮   │            |
|           │   │         │   │            |
|           │   │  5 dias │   │            |
|           │   │ seguidos│   │            |
|           │   │         │   │            |
|           │   ╰─────────╯   │            |
|           ╰─────────────────╯            |
|         conjugation   vocabulary         |
|            72%           48%             |
|                                          |
|  +--------------------------------------+|
|  |   12 conjugation cards due           ||
|  |    8 vocabulary cards due            ||
|  +--------------------------------------+|
|                                          |
|   [ Conjugations | Vocabulary ]          |
|         (segmented picker)               |
|                                          |
|  [========== Praticar ===========]       |
|                                          |
+------------------------------------------+
```

### Rings Detail (ASCII representation)

```
        Outer ring = Conjugation mastery (green)
        Inner ring = Vocabulary mastery (blue)
        Center = Streak count

            ╭────────────────╮
          ╭─┤  ╭──────────╮  ├─╮
         │  │  │  ╭────╮  │  │  │
         │  │  │  │ 5  │  │  │  │
         │  │  │  │days│  │  │  │
         │  │  │  ╰────╯  │  │  │
          ╰─┤  ╰──────────╯  ├─╯
            ╰────────────────╯
        ◄─── 72% ───►  ◄─ 48% ─►
       (green, conj)    (blue, vocab)
```

### State Transitions

```
[App Launch]
     │
     ▼
[Home: Rings + Smart CTA]
     │
     ├── (default: auto-selected type)
     │        │
     │        ▼
     │   Tap "Praticar" ──► [Practice: auto-selected type]
     │
     └── Tap segment to override
              │
              ▼
         Tap "Praticar" ──► [Practice: user-selected type]
```

### Segmented Picker States

```
Normal (both have due cards):
  [ Conjugations (12) | Vocabulary (8) ]
         ▲ selected

Only one type has cards:
  [ Conjugations (12) |   Vocabulary   ]
         ▲ auto-selected    (dimmed, 0 due)

Neither has cards:
  [    All caught up! 🎉    ]
  (single label, no picker, button hidden)
```

### Assumptions

- Users primarily want the "just start" experience (like Duolingo's single path)
- The segmented picker is an optional override, not the primary interaction
- Concentric rings are visually compelling over the painted background
- Users will learn that rings represent mastery over time
- The streak is the most motivating single number (placed at ring center)
- Auto-selection via `SessionTypeSelector` is good enough for most sessions

### Pros

- Maintains current one-button flow (lowest friction)
- Beautiful, glanceable progress visualization
- Streak prominently featured (proven engagement driver)
- Segmented control is a familiar iOS pattern
- Minimal vertical space usage
- Ring fill animation on return from practice is satisfying
- Works well as a widget preview (rings + due count)

### Cons

- Still somewhat hidden information (segmented control shows one mode's detail at a time)
- Concentric rings may be hard to read on small screens
- Custom ring drawing is more complex than SwiftUI `Gauge`
- Users might not understand rings without onboarding
- Auto-selection may frustrate users who prefer the non-recommended type
- Segmented picker adds a tap vs. Design A's direct card tap

---

## Design C: Hero Card + Peek

The most urgent practice mode gets a large "hero" card taking most of the screen. The secondary mode peeks from the bottom as a compact bar. The hero auto-switches based on urgency. Inspired by App Store "Today" tab and Duolingo's focused single-path approach.

### Layout (Conjugation is hero)

```
+------------------------------------------+
|  Via Vereda                         [gear]|
|                                          |
|  +--------------------------------------+|
|  |                                      ||
|  |     ╭─────╮                          ||
|  |     │ 72% │    Conjugations          ||
|  |     ╰─────╯                          ||
|  |                                      ||
|  |     12 cards due                     ||
|  |     5 dia streak                     ||
|  |                                      ||
|  |     Tenses: presente, perfeito       ||
|  |                                      ||
|  |  [========= Praticar =========]      ||
|  |                                      ||
|  +--------------------------------------+|
|                                          |
|  +--------------------------------------+|
|  | Vocabulary  48%  ·  8 due   [>]      ||
|  +--------------------------------------+|
|                                          |
+------------------------------------------+
```

### Layout (Vocabulary is hero - after auto-switch)

```
+------------------------------------------+
|  Via Vereda                         [gear]|
|                                          |
|  +--------------------------------------+|
|  |                                      ||
|  |     ╭─────╮                          ||
|  |     │ 48% │    Vocabulary            ||
|  |     ╰─────╯                          ||
|  |                                      ||
|  |     8 cards due                      ||
|  |     5 dia streak                     ||
|  |                                      ||
|  |     Level: A1-A2                     ||
|  |                                      ||
|  |  [========= Praticar =========]      ||
|  |                                      ||
|  +--------------------------------------+|
|                                          |
|  +--------------------------------------+|
|  | Conjugations  72%  · 12 due  [>]     ||
|  +--------------------------------------+|
|                                          |
+------------------------------------------+
```

### State Transitions

```
[App Launch]
     │
     ▼
[SessionTypeSelector determines hero]
     │
     ├── Hero has older due cards ──► Show as hero
     │
     ▼
[Home: Hero card + Peek bar]
     │
     ├── Tap hero's "Praticar" ──► [Practice: hero type]
     │
     └── Tap peek bar ──► [Swap: peek becomes hero]
                                │
                                └── Tap "Praticar" ──► [Practice: new hero type]

[After completing a session]
     │
     ▼
[Return to Home]
     │
     ├── Completed type now caught up ──► Other type becomes hero
     └── Both still have cards ──► Same hero (unless other more urgent now)
```

### Peek Bar States

```
Has due cards (tappable, swap):
  +--------------------------------------+
  | Vocabulary  48%  ·  8 due   [swap]   |
  +--------------------------------------+

All caught up:
  +--------------------------------------+
  | Vocabulary  48%  ·  All done  ✓      |
  +--------------------------------------+
  (not tappable, just informational)

Both caught up:
  +--------------------------------------+
  |    🎉  Tudo completo por agora!      |
  +--------------------------------------+
  (hero shows next review time)
```

### Assumptions

- Users typically practice one type per session (validated by current SessionTypeSelector logic)
- The "most urgent" type should be the most prominent
- Users rarely need to override the auto-selection
- A compact peek bar provides enough context for the secondary mode
- Hero card has room for richer contextual info (tenses, levels)
- Swapping hero/peek is an infrequent action

### Pros

- Maximum focus on the recommended practice type
- Room for richer contextual information in the hero card
- Clear visual hierarchy (big = important, small = secondary)
- Very close to current UX (one prominent CTA) but more informative
- The peek bar satisfies "both visible" without cluttering
- Hero card can show mode-specific metadata (tenses for conjugation, levels for vocab)
- Swipe-up on peek bar could expand it (future gesture enhancement)

### Cons

- Secondary mode is de-emphasized (may be overlooked)
- Swapping hero/peek adds a tap before practicing the secondary type (2 taps total)
- Auto-selection logic must be reliable or users will be frustrated
- Hero card with contextual info may be "too much" for quick-glance usage
- The peek bar pattern is less standard on iOS than full cards
- Animation of hero swap needs to be smooth to feel good

---

## Design D: Scrolling Rings Dashboard

A vertically scrollable dashboard with distinct sections: combined activity rings at top, then individual mode sections with stats and start buttons. Inspired by Apple Health's scrollable favorites and Apple Fitness's workout summary.

### Layout

```
+------------------------------------------+
|  Via Vereda                         [gear]|
|                                          |
|           ╭─────────────────╮            |
|           │  ╭──────────╮   │            |
|           │  │   5 🔥   │   │            |
|           │  │  streak  │   │            |
|           │  ╰──────────╯   │            |
|           ╰─────────────────╯            |
|          conj: 72%  vocab: 48%           |
|                                          |
|  ─── Conjugations ──────────────────     |
|                                          |
|  +--------------------------------------+|
|  |  12 cards due · A1-A2                ||
|  |                                      ||
|  |  Tenses practiced:                   ||
|  |  [presente] [perfeito] [+3 more]     ||
|  |                                      ||
|  |  [========= Praticar =========]      ||
|  +--------------------------------------+|
|                                          |
|  ─── Vocabulary ────────────────────     |
|                                          |
|  +--------------------------------------+|
|  |  8 cards due · A1-A2                 ||
|  |                                      ||
|  |  Last session: 85% correct           ||
|  |  Words mastered: 142                 ||
|  |                                      ||
|  |  [========= Praticar =========]      ||
|  +--------------------------------------+|
|                                          |
|  ─── This Week ─────────────────────    |
|  |  Mo Tu We Th Fr Sa Su               ||
|  |  ●  ●  ●  ●  ○  ○  ○               ||
|  +--------------------------------------+|
|                                          |
+------------------------------------------+
```

### Scroll Behavior

```
[Initial state: rings visible, first card partially visible]
     │
     ▼ scroll down
     │
[Rings scroll away, conjugation card fills screen]
     │
     ▼ scroll down
     │
[Vocabulary card fills screen]
     │
     ▼ scroll down
     │
[Weekly activity heatmap visible]
```

### State Transitions

```
[App Launch]
     │
     ▼
[Home: Dashboard (scrollable)]
     │
     ├── Scroll to Conjugation section
     │        │
     │        └── Tap "Praticar" ──► [Practice: Conjugation]
     │
     ├── Scroll to Vocabulary section
     │        │
     │        └── Tap "Praticar" ──► [Practice: Vocabulary]
     │
     └── No scroll needed if first section has due cards
              │
              └── Tap "Praticar" ──► [Practice: top section type]
```

### Section Ordering Logic

```
Priority ordering (top = most urgent):
1. Type with oldest overdue cards appears first
2. Type with only new cards appears second
3. "All caught up" type appears last

The order auto-adjusts on each loadData() call.
```

### Assumptions

- Users are comfortable scrolling (standard iOS behavior)
- The first section's "Praticar" button is visible without scrolling (above fold)
- Users benefit from seeing detailed per-mode stats (tense pills, word counts)
- A weekly heatmap adds motivation without cluttering the primary flow
- Section ordering by urgency ensures the most important action is always at the top
- The screen doesn't feel empty for new users (all sections have "getting started" content)

### Pros

- Maximum information density without feeling cramped
- Room for mode-specific details (tense pills, accuracy stats, word counts)
- Scales naturally to 3+ practice modes (just add sections)
- Weekly heatmap adds gentle gamification
- Follows standard iOS scrolling patterns (Health, Fitness)
- Each section is independently actionable
- Activity rings provide satisfying at-a-glance progress

### Cons

- Requires scrolling to reach vocabulary if conjugation is first
- Two "Praticar" buttons on screen while scrolling may feel unusual
- More vertical space usage (may feel like "too much app" for a quick daily practice)
- Dashboard pattern might feel overbuilt for an app with only 2 modes
- Weekly heatmap adds complexity to the ViewModel
- Less focused than designs with a single CTA
- Initial load may feel slower visually with more content to render

---

## Design E: Floating Action Cards with Gesture

Two overlapping cards with a swipe/drag gesture to switch between them. The front card is the active mode; swipe to reveal the other. Inspired by Tinder-style card stacks and Apple Wallet's card fan.

### Layout (Conjugation in front)

```
+------------------------------------------+
|  Via Vereda                         [gear]|
|                                          |
|      5 dias seguidos · 72% total         |
|                                          |
|  +--------------------------------------+|
|  |╔════════════════════════════════════╗ ||
|  |║                                    ║ ||
|  |║      ╭─────╮                      ║ ||
|  |║      │ 72% │   Conjugations       ║ ||
|  |║      ╰─────╯                      ║ ||
|  |║                                    ║ ||
|  |║      12 cards due                  ║ ||
|  |║                                    ║ ||
|  |║  [========= Praticar =========]   ║ ||
|  |║                                    ║ ||
|  |╚════════════════════════════════════╝ ||
|  | ╔══════════════════════════════════╗  ||  <-- peek of back card
|  | ║  Vocabulary · 8 due · 48%       ║  ||
|  | ╚══════════════════════════════════╝  ||
|  +--------------------------------------+|
|                                          |
|       ← swipe to switch →               |
|       ·  ○   (page dots)                |
+------------------------------------------+
```

### After Swipe (Vocabulary in front)

```
+------------------------------------------+
|  Via Vereda                         [gear]|
|                                          |
|      5 dias seguidos · 72% total         |
|                                          |
|  +--------------------------------------+|
|  |╔════════════════════════════════════╗ ||
|  |║                                    ║ ||
|  |║      ╭─────╮                      ║ ||
|  |║      │ 48% │   Vocabulary         ║ ||
|  |║      ╰─────╯                      ║ ||
|  |║                                    ║ ||
|  |║      8 cards due                   ║ ||
|  |║                                    ║ ||
|  |║  [========= Praticar =========]   ║ ||
|  |║                                    ║ ||
|  |╚════════════════════════════════════╝ ||
|  | ╔══════════════════════════════════╗  ||
|  | ║  Conjugations · 12 due · 72%    ║  ||
|  | ╚══════════════════════════════════╝  ||
|  +--------------------------------------+|
|                                          |
|       ← swipe to switch →               |
|       ○  ·   (page dots)                |
+------------------------------------------+
```

### State Transitions

```
[App Launch]
     │
     ▼
[Front card = most urgent type]
     │
     ├── Tap "Praticar" on front card ──► [Practice: front type]
     │
     ├── Swipe left/right ──► [Cards swap with spring animation]
     │         │
     │         └── Tap "Praticar" ──► [Practice: new front type]
     │
     └── Tap peek of back card ──► [Cards swap]
```

### Animation Spec

```
Swipe gesture:
  - Threshold: 50pt horizontal drag
  - Front card slides out with rotation (-5°) and scale (0.95)
  - Back card slides in with spring animation
  - Duration: 0.4s, spring damping: 0.7
  - Page dots update simultaneously
  - Haptic: UIImpactFeedbackGenerator(.medium) on swap
```

### Assumptions

- Users will discover the swipe gesture (page dots hint at it)
- The peek of the back card provides enough visibility of the alternative
- Swipe gestures don't conflict with system edge swipes
- Card swap animation is smooth at 60fps (simple transform, no reflow)
- The most urgent type is always shown first on app launch
- Users practicing daily will rarely need to swap (auto-selection is good)

### Pros

- Playful, delightful interaction (card swipe feels fun)
- Compact - uses same space as a single card
- Clear which mode is "active" (the front card)
- Peek of back card ensures users know there's an alternative
- Spring animation feels native and polished
- Page dots provide familiar affordance
- Novel without being confusing

### Cons

- Gesture discoverability is always a challenge (HIG warns against gesture-only interactions)
- Only one mode's full stats visible at a time (must swipe to see both)
- Swipe gesture may conflict with NavigationStack's back gesture
- More complex implementation (DragGesture, transforms, z-ordering)
- Accessibility concerns: swipe gesture needs VoiceOver alternative
- Page dots feel slightly "old iOS" (pre-iOS 14 onboarding style)
- Less information density than stacked cards (Design A)

---

## Comparison Matrix

| Criterion | A: Dual Cards | B: Rings+Smart | C: Hero+Peek | D: Dashboard | E: Floating |
|-----------|:---:|:---:|:---:|:---:|:---:|
| One-tap to practice | 1 tap | 1 tap | 1 tap (hero) | 1 tap (top) | 1 tap |
| Both modes visible | Full | Partial (rings) | Partial (peek) | Full (scroll) | Partial (peek) |
| Per-mode progress | Yes | Yes (rings) | Yes | Yes | Yes |
| Information density | Medium | Low | Medium | High | Low |
| Vertical space | Medium | Low | Medium | High | Medium |
| Implementation complexity | Low | Medium | Medium | High | High |
| iOS-native feel | High | High | Medium | High | Medium |
| Scales to 3+ modes | Easy | Hard | Hard | Easy | Hard |
| Discoverability | Excellent | Good | Good | Excellent | Fair |
| Decision paralysis risk | Low-Med | None | None | Low-Med | None |
| Accessibility | Excellent | Good | Good | Excellent | Fair |

### Recommendation

**Design A (Dual Practice Cards)** offers the best balance of information visibility, one-tap access, implementation simplicity, and iOS-native feel. It's the safest choice with the highest discoverability.

**Design B (Rings + Smart Start)** is the best choice if you want to preserve the current single-CTA flow while adding visual progress. It's lower risk and feels closest to the current UX.

**Design C (Hero + Peek)** is best if you believe users almost always want the auto-recommended type and rarely override. It maximizes information for the primary mode.

**Design D (Dashboard)** is best if you plan to add more practice modes, stats, or gamification in the future. It's the most extensible but risks over-building.

**Design E (Floating Cards)** is the most delightful/playful but has the highest implementation risk and accessibility concerns.

---

## Technical Notes

### Shared Requirements (all designs)

1. **HomeViewModel changes:**
   - Split `mastery` into `conjugationMastery` and `vocabularyMastery`
   - Expose `conjugationDueCount` and `vocabularyDueCount` directly (already available via `sessionRecommendation`)
   - Add `nextReviewDate(for: SessionType)` for "caught up" states

2. **New ViaVeredaUI components:**
   - `PracticeCardView` - reusable card with progress gauge + stats + CTA
   - `MasteryRing` - circular progress indicator using SwiftUI `Gauge` or custom `Path`

3. **Navigation changes:**
   - NavigationRouter needs to know which type was selected (already supports this via `sessionCards` containing typed `AnyCard`)
   - For Design A/D: `NavigationLink` per card instead of single button
   - For iOS 26: Add `@Namespace` for zoom transitions

4. **Data model:** No changes needed. `SessionTypeRecommendation` already provides `conjugationDueCount`, `vocabularyDueCount`, and `recommendedType`.

### SwiftUI Implementation Sketch (Design A)

```swift
struct HomeView: View {
    @Namespace private var practiceTransition

    var body: some View {
        NavigationStack(path: $router.path) {
            VStack(spacing: 24) {
                streakBanner

                PracticeCard(
                    type: .conjugation,
                    mastery: vm.conjugationMastery,
                    dueCount: vm.conjugationDueCount,
                    onStart: { startPractice(.conjugation) }
                )
                .matchedTransitionSource(id: "conjugation", in: practiceTransition)

                PracticeCard(
                    type: .vocabulary,
                    mastery: vm.vocabularyMastery,
                    dueCount: vm.vocabularyDueCount,
                    onStart: { startPractice(.vocabulary) }
                )
                .matchedTransitionSource(id: "vocabulary", in: practiceTransition)
            }
            .background { BackgroundView() }
            .navigationDestination(for: AppDestination.self) { dest in
                switch dest {
                case .practiceSession:
                    PracticeSessionView(cards: router.sessionCards)
                        .navigationTransition(.zoom(
                            sourceID: router.lastSessionType.rawValue,
                            in: practiceTransition
                        ))
                }
            }
        }
    }
}
```

---

## Open Questions

1. Should the "caught up" state for a mode still allow tapping to practice new cards, or should it be disabled?
2. Should we show per-mode streaks (e.g., "3 days of conjugation practice") or keep a single combined streak?
3. For Design B: Should the segmented picker be persistent or only appear when both modes have due cards?
4. Should there be a "practice both" option that mixes conjugation and vocabulary in one session?
5. How should the home screen behave for a brand-new user with 0 practice history? (Onboarding vs. immediate cards)
