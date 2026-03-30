# Via Vereda BR - Portuguese Verb Conjugation App

A spaced repetition iOS app for learning Brazilian Portuguese verb conjugations.

## ✅ Implementation Status

**Fully Implemented** - All 11 phases complete with 34 passing tests!

### What's Built

- ✅ **Core Models**: CEFRLevel, Card Protocol, ConjugationCard, PracticeRecord
- ✅ **SM-2 Algorithm**: Complete spaced repetition with correct/incorrect handling
- ✅ **Card Selection Engine**: Filter by CEFR level, tense, due/new prioritization
- ✅ **Data Layer**: JSON loading, SwiftData persistence
- ✅ **SwiftUI Interface**: Home, Practice Session, Results, Settings views
- ✅ **Localization**: PT-BR and EN strings
- ✅ **Sample Data**: 10 A1-level conjugation cards

### Test Coverage

```bash
swift test
# ✔ 34 tests in 8 suites - All passing!
```

## Architecture

```
├── Sources/ViaVeredaCore/          # Core Swift Package
│   ├── Models/                   # Domain models
│   ├── CardEngine/               # Card protocol & selector
│   ├── SpacedRep/                # SM-2 algorithm
│   └── Data/                     # JSON loading & SwiftData
├── Tests/ViaVeredaCoreTests/       # Comprehensive test suite
├── Via Vereda/                      # SwiftUI App
│   ├── Features/                 # Home, Practice, Settings
│   ├── Design/                   # Brazilian color palette
│   └── Localization/             # PT-BR & EN strings
└── Package.swift                 # Swift Package configuration
```

## Tech Stack

- **Swift 6** with strict concurrency
- **SwiftUI** for interface
- **SwiftData** for persistence
- **Swift Testing** framework
- **TDD approach** throughout

## Running the Tests

```bash
swift test
```

All 34 tests pass, covering:
- CEFR level ordering
- Card protocol conformance
- SM-2 algorithm correctness
- Card selection logic
- JSON parsing
- SwiftData entity conversion

## Next Steps to Run in iOS Simulator

To run this as an iOS app, you'll need to:

1. **Create Xcode Project**:
   ```bash
   open Package.swift
   # Xcode will create a workspace
   ```

2. **Add App Target**:
   - File → New → Target → iOS App
   - Link to ViaVeredaCore library
   - Add SwiftUI files from Via Vereda/ directory
   - Add Info.plist
   - Add Data files as bundle resources

3. **Run**:
   - Select iPhone simulator
   - Press ⌘R to build and run

## Project Features

### Spaced Repetition
- SM-2 algorithm with automatic interval calculation
- Ease factor adjustments (1.3 - 3.0 range)
- Due date tracking
- Progress persistence via SwiftData

### Card System
- Generic Card protocol for extensibility
- ConjugationCard with sentence context
- Support for multiple CEFR levels (A1-C2)
- Tense filtering (10 Portuguese tenses)

### UI Features
- Brazilian flag-inspired color palette
- Multiple-choice and typing input modes
- Progress tracking
- Stats dashboard
- Configurable settings

## Sample Data

Includes 10 A1-level cards covering:
- ser (to be)
- estar (to be - location/state)
- ter (to have)
- falar (to speak)
- comer (to eat)

## Localization

Full support for:
- 🇧🇷 Portuguese (PT-BR)
- 🇺🇸 English (EN)

## Commits

25 commits following TDD:
- 1 project setup
- 23 feature implementations
- 1 fix

Each commit includes passing tests before and after implementation.
