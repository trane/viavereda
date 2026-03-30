# Unified Multi-Meanings Card UI

**Date:** 2026-01-21
**Status:** Proposal
**Related:** Multi-context vocabulary practice (PT→EN direction)

## Problem Statement

Currently, the multi-meanings vocabulary practice uses separate screens:
1. **Input screen**: Shows word + current context pill + "X de Y" progress
2. **Result screen**: Shows user answer feedback (correct/incorrect)
3. **Review screen**: Shows final summary of all meanings

This creates a disjointed experience. Users lose context between states and can't see their overall progress during the exercise.

## Design Goals

1. **Single unified card** that updates in place
2. **Always visible pill list** showing all meanings with their states
3. **Clear visual hierarchy**: current question > completed items > upcoming items
4. **Keyboard-friendly**: Important content visible when keyboard is shown
5. **Progressive disclosure**: Answers revealed only after user attempts each one

## Pill States

Each meaning pill has three states:

| State | Icon | Context | Answer | Appearance |
|-------|------|---------|--------|------------|
| **Upcoming** | `○` (empty circle) | Visible | Blurred | Muted/dim |
| **Correct** | `✓` (checkmark) | Visible | Visible (green) | Normal |
| **Incorrect** | `✗` (X mark) | Visible | Visible (green) | Normal |

---

## Option A: Vertical Stack with Expandable Current

The current meaning expands to show the input area, while others remain as compact pills.

### State A1: First question (no keyboard)

```
┌─────────────────────────────────────┐
│ [B1]                   1 de 4 concluído │
│                                     │
│              correr                 │
│                                     │
│  ┌─────────────────────────────────┐│
│  │ ○ [A1] general          ░░░░░░ ││  ← current (expanded)
│  │                                 ││
│  │   ┌─────────────────────────┐   ││
│  │   │ Digite a tradução...    │   ││
│  │   └─────────────────────────┘   ││
│  │                                 ││
│  │   [      Verificar       ]      ││
│  └─────────────────────────────────┘│
│                                     │
│  ○ [B1] general / sport    ░░░░░░   │ ← upcoming (compact)
│  ○ [B1] progress           ░░░░░░   │
│  ○ [B1] vehicles           ░░░░░░   │
│                                     │
└─────────────────────────────────────┘
```

### State A2: First question answered (correct)

```
┌─────────────────────────────────────┐
│ [B1]                   1 de 4 concluído │
│                                     │
│              correr                 │
│                                     │
│  ┌─────────────────────────────────┐│
│  │ ○ [B1] general / sport  ░░░░░░ ││  ← current (expanded)
│  │                                 ││
│  │   ┌─────────────────────────┐   ││
│  │   │ Digite a tradução...    │   ││
│  │   └─────────────────────────┘   ││
│  │                                 ││
│  │   [      Verificar       ]      ││
│  └─────────────────────────────────┘│
│                                     │
│  ✓ [A1] general            to rush  │ ← completed (green)
│  ○ [B1] progress           ░░░░░░   │ ← upcoming
│  ○ [B1] vehicles           ░░░░░░   │
│                                     │
└─────────────────────────────────────┘
```

### State A3: With keyboard shown

```
┌─────────────────────────────────────┐
│ [B1]                   2 de 4 concluído │
│                                     │
│              correr                 │
│                                     │
│  ┌─────────────────────────────────┐│
│  │ ○ [B1] progress         ░░░░░░ ││
│  │   ┌─────────────────────────┐   ││
│  │   │ to go|                  │   ││
│  │   └─────────────────────────┘   ││
│  └─────────────────────────────────┘│
│  ✓ [A1] general            to rush  │
│  ✓ [B1] general / sport    to run   │
│┌────────────────────────────────────┐│
││ q w e r t y u i o p              ││
││ a s d f g h j k l                ││
││ z x c v b n m ⌫                  ││
│└────────────────────────────────────┘│
└─────────────────────────────────────┘
```

### State A4: All complete (review integrated)

```
┌─────────────────────────────────────┐
│ [B1]                   4 de 4 concluído │
│                                     │
│              correr                 │
│                                     │
│                ★                    │  ← if all correct
│         Perfeito!                   │
│                                     │
│  ✓ [A1] general            to rush  │
│  ✓ [B1] general / sport    to run   │
│  ✗ [B1] progress           to go    │  ← incorrect shows correct
│  ✓ [B1] vehicles           to go fast│
│                                     │
│  [       Continuar        ]         │
│                                     │
└─────────────────────────────────────┘
```

### Pros
- Clear visual hierarchy
- Pills always visible
- Natural top-to-bottom flow

### Cons
- Vertical scrolling might be needed for many meanings
- Expansion animation could feel disruptive

---

## Option B: Fixed Header + Scrollable Pills

Header stays fixed, pills scroll independently, current question always at top of pill area.

### State B1: Input phase

```
┌─────────────────────────────────────┐
│ [B1]              correr            │  ← fixed header
│─────────────────────────────────────│
│  ▼ [B1] progress                    │  ← current (highlighted)
│    ┌─────────────────────────────┐  │
│    │ Digite a tradução...        │  │
│    └─────────────────────────────┘  │
│    [       Verificar        ]       │
│─────────────────────────────────────│
│  2 de 4 concluído                   │
│  ✓ [A1] general            to rush  │
│  ✗ [B1] general / sport    to run   │
│  ○ [B1] vehicles           ░░░░░░   │
└─────────────────────────────────────┘
```

### State B2: Result shown inline

```
┌─────────────────────────────────────┐
│ [B1]              correr            │
│─────────────────────────────────────│
│  ✗ [B1] progress                    │  ← just answered (wrong)
│                                     │
│    ̶t̶o̶ ̶w̶a̶l̶k̶                          │  ← strikethrough red
│    to go                            │  ← correct answer green
│                                     │
│    [       Continuar        ]       │
│─────────────────────────────────────│
│  3 de 4 concluído                   │
│  ✓ [A1] general            to rush  │
│  ✗ [B1] general / sport    to run   │
│  ○ [B1] vehicles           ░░░░░░   │
└─────────────────────────────────────┘
```

### State B3: With keyboard

```
┌─────────────────────────────────────┐
│ [B1]              correr            │
│─────────────────────────────────────│
│  ▼ [B1] vehicles                    │
│    ┌─────────────────────────────┐  │
│    │ fast|                       │  │
│    └─────────────────────────────┘  │
│─────────────────────────────────────│
│  3 de 4 concluído                   │
│┌────────────────────────────────────┐
││ q w e r t y u i o p              ││
││ a s d f g h j k l                ││
││ z x c v b n m ⌫                  ││
│└────────────────────────────────────┘
└─────────────────────────────────────┘
```

### Pros
- Word always visible in header
- Clear separation between current and completed
- Completed pills can scroll if needed

### Cons
- Two sections might feel disconnected
- Less vertical space for current question

---

## Option C: Card Flip / Transform in Place

Single pill represents current question, transforms to show result, then shrinks to join completed list.

### State C1: Answering first question

```
┌─────────────────────────────────────┐
│                                     │
│              correr                 │
│                                     │
│  ┌─────────────────────────────────┐│
│  │                                 ││
│  │     [B1] progress               ││  ← large, centered
│  │                                 ││
│  │     ░░░░░░░░░░░░░░              ││  ← blurred answer
│  │                                 ││
│  │ ┌─────────────────────────────┐ ││
│  │ │ Digite a tradução...        │ ││
│  │ └─────────────────────────────┘ ││
│  │                                 ││
│  │     [       Verificar      ]    ││
│  │                                 ││
│  └─────────────────────────────────┘│
│                                     │
│  1 de 4 concluído                   │
│  ○ general    ○ gen./sport    ○ veh│  ← mini indicators
│                                     │
└─────────────────────────────────────┘
```

### State C2: Answer revealed (transform animation)

```
┌─────────────────────────────────────┐
│                                     │
│              correr                 │
│                                     │
│  ┌─────────────────────────────────┐│
│  │                                 ││
│  │     [B1] progress               ││
│  │                                 ││
│  │     ̶t̶o̶ ̶w̶a̶l̶k̶                      ││  ← red strikethrough
│  │     to go                       ││  ← green correct
│  │                                 ││
│  │     O dia correu bem.           ││  ← example revealed
│  │                                 ││
│  │     [      Continuar      ]     ││
│  │                                 ││
│  └─────────────────────────────────┘│
│                                     │
│  1 de 4 concluído                   │
│  ○ general    ○ gen./sport    ○ veh│
│                                     │
└─────────────────────────────────────┘
```

### State C3: Transitioning to next (shrink animation)

The answered card shrinks down and joins the indicator row, next card expands.

```
┌─────────────────────────────────────┐
│                                     │
│              correr                 │
│                                     │
│  ┌─────────────────────────────────┐│
│  │                                 ││
│  │     [B1] vehicles               ││  ← next question
│  │                                 ││
│  │     ░░░░░░░░░░░░░░              ││
│  │                                 ││
│  │ ┌─────────────────────────────┐ ││
│  │ │ Digite a tradução...        │ ││
│  │ └─────────────────────────────┘ ││
│  │                                 ││
│  │     [       Verificar      ]    ││
│  │                                 ││
│  └─────────────────────────────────┘│
│                                     │
│  2 de 4 concluído                   │
│  ✓ rush    ✓ run    ✗ go    ○ veh  │  ← progress pills
│                                     │
└─────────────────────────────────────┘
```

### State C4: All complete (pills expand for review)

```
┌─────────────────────────────────────┐
│                                     │
│              correr                 │
│                                     │
│                ★                    │
│         3 de 4 corretas             │
│                                     │
│  ┌─────────────────────────────────┐│
│  │ ✓ [A1] general          to rush ││
│  │ ✓ [B1] general / sport  to run  ││
│  │ ✗ [B1] progress         to go   ││
│  │ ✓ [B1] vehicles         to go   ││
│  └─────────────────────────────────┘│
│                                     │
│        [      Continuar      ]      │
│                                     │
└─────────────────────────────────────┘
```

### With keyboard

```
┌─────────────────────────────────────┐
│              correr                 │
│  ┌─────────────────────────────────┐│
│  │  [B1] progress                  ││
│  │  ┌───────────────────────────┐  ││
│  │  │ to go|                    │  ││
│  │  └───────────────────────────┘  ││
│  └─────────────────────────────────┘│
│  2 de 4  ✓ ✓ ○ ○                    │
│┌────────────────────────────────────┐
││ q w e r t y u i o p              ││
││ a s d f g h j k l                ││
││ z x c v b n m ⌫                  ││
│└────────────────────────────────────┘
└─────────────────────────────────────┘
```

### Pros
- Most focused experience - one thing at a time
- Elegant animations possible
- Minimal visual noise during input
- Works well with keyboard shown

### Cons
- Less context about other meanings
- More animation complexity
- Progress indicators might be too small

---

## Recommendation

**Option A (Vertical Stack with Expandable Current)** provides the best balance:

1. **Always visible pills** - Users see all meanings and their status
2. **Natural flow** - Top-to-bottom reading order
3. **Clear current question** - Expanded area draws focus
4. **Keyboard-friendly** - Completed pills at bottom stay visible
5. **Built-in review** - No separate screen needed, just shows final state

### Implementation Notes

1. Use `ScrollView` with `ScrollViewReader` to keep current pill visible
2. Animate pill expansion/collapse with `.matchedGeometryEffect`
3. Blur effect on answer text until revealed
4. Consider `@FocusState` to auto-scroll when keyboard appears
5. Progress text changes from "X de Y" to "X de Y concluído"

### Alternative: Hybrid A+C

Consider combining Option A's pill list with Option C's bottom mini-indicators for keyboard mode. When keyboard is shown, collapse all completed pills into small status dots at the bottom, keeping only the current expanded input visible.

---

## Open Questions

1. Should incorrect answers show the user's wrong answer, or just highlight the pill as incorrect?
2. How to handle 5+ meanings without excessive scrolling?
3. Should there be a "review all" expansion after completion, or just the list view?
4. Audio speak button placement - in each pill or centralized?
