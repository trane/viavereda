# Fix Code Generator Compile Memory Issue

**Status:** Resolved
**Date:** 2026-01-09
**Resolution Date:** 2026-01-10
**Problem:** Swift compiler uses 100GB+ memory when compiling generated literal arrays
**Solution:** Implemented Chunked Builder Pattern - splits data into ~500-item chunks, compiles in ~53 seconds

## The Goal

Generate Swift code from `app-data.json` at build time so that:
1. No JSON parsing at app launch (currently ~200-500ms)
2. Type-safe access to data
3. Data compiled into binary

## What We Tried

### Approach 1: Literal Swift Arrays (Failed - Memory)

Generated code like:
```swift
public static let forms: [GeneratedForm] = [
    GeneratedForm(id: FormID("falar-presente-1s"), lemma: LemmaID("falar"), tense: "presente", person: "1s", form: "falo", cefrLevel: "A1"),
    GeneratedForm(id: FormID("falar-presente-3s"), lemma: LemmaID("falar"), tense: "presente", person: "3s", form: "fala", cefrLevel: "A1"),
    // ... 12,000 more entries
]
```

**Result:** Swift compiler consumed 100GB+ virtual memory (8GB+ physical), took forever, eventually killed by OOM or user.

**Why:** The Swift type checker has exponential complexity with large literal arrays. Each element needs type inference, and the array literal itself needs type checking. With 12k forms + 3k sentences, this explodes.

### Approach 2: Base64 + JSON (Failed - Runtime)

Generated code like:
```swift
private let embeddedDataBase64: String = """
eyJ2ZXJzaW9uIjoiMi4wIiwibWV0YWRhdGEiOns...
"""

// Lazy decode at runtime
public static var forms: [GeneratedForm] {
    cachedData.forms
}
```

**Result:** Compiles fast (~2 seconds), but runtime decode takes 1-2 seconds - same as (or worse than) original JSON loading.

**Why:** We're still doing JSON parsing, just from an embedded string instead of a file. Plus base64 decode overhead.

## The Core Problem

Swift's type checker struggles with large collection literals because:

1. **Type inference per element** - Each `GeneratedForm(...)` initializer call needs type checking
2. **Array literal type unification** - The compiler must verify all elements conform to the array's element type
3. **Expression complexity** - A 12,000-element array literal is one giant expression

This is a known Swift compiler limitation. See:
- https://github.com/apple/swift/issues/45295
- https://forums.swift.org/t/compile-time-issues-with-large-arrays/

## Potential Solutions to Explore

### 1. Split Into Many Small Files

Instead of one file with all data, generate:
```
Generated/
├── Forms_0000_0999.swift      # Forms 0-999
├── Forms_1000_1999.swift      # Forms 1000-1999
├── ...
├── Sentences_0000_0499.swift
├── ...
└── ViaVeredaData.swift        # Aggregates all
```

Each file has a small array (~1000 elements). The aggregator combines them:
```swift
public static var forms: [GeneratedForm] {
    Forms_0000_0999.forms + Forms_1000_1999.forms + ...
}
```

**Pros:** Each file compiles quickly
**Cons:** Many files, array concatenation at runtime (though this is fast)

### 2. Binary Plist + Byte Array Literal

Encode data as binary plist, embed as raw bytes:
```swift
private let embeddedData: [UInt8] = [
    0x62, 0x70, 0x6c, 0x69, 0x73, 0x74, 0x30, 0x30,
    // ... ~3MB of bytes
]

// Decode with PropertyListDecoder (5-10x faster than JSON)
```

**Pros:** Byte array literals are simple for compiler, plist decode is fast
**Cons:** Still generates large file, may still have memory issues with 3M+ byte literals

### 3. Lazy Per-Item Initialization

Instead of array literals, use computed properties with switch:
```swift
public static func form(at index: Int) -> GeneratedForm {
    switch index {
    case 0: return GeneratedForm(id: "falar-presente-1s", ...)
    case 1: return GeneratedForm(id: "falar-presente-3s", ...)
    // ...
    }
}
```

**Pros:** No array literal type checking
**Cons:** Huge switch statement may have similar issues, no array access pattern

### 4. String Tables + Parsing

Store data as simple string tables, parse into structs:
```swift
private let formData: [String] = [
    "falar-presente-1s|falar|presente|1s|falo|A1",
    "falar-presente-3s|falar|presente|3s|fala|A1",
    // ...
]

// Parse on first access
```

**Pros:** String literals are simple, no struct initializer type checking
**Cons:** Parsing overhead at runtime (though less than JSON)

### 5. StaticString + Unsafe Parsing

Use `StaticString` which is embedded directly in binary:
```swift
private let rawData: StaticString = "..."
// Use withUTF8Buffer for zero-copy access
```

**Pros:** True zero-copy from binary
**Cons:** Complex parsing, limited to ASCII-safe data

### 6. Code Generation Without Literals

Generate code that builds data programmatically:
```swift
private static func buildForms() -> [GeneratedForm] {
    var forms: [GeneratedForm] = []
    forms.reserveCapacity(12283)
    forms.append(GeneratedForm(id: "falar-presente-1s", ...))
    forms.append(GeneratedForm(id: "falar-presente-3s", ...))
    // ...
    return forms
}
```

**Pros:** No array literal, each append is a simple statement
**Cons:** May still be slow to compile, generates huge function

### 7. Hybrid: Types + Embedded Resource

Generate only type definitions and accessors. Keep data as embedded resource:
```swift
// Generated types
public struct GeneratedForm: Codable { ... }

// Load from embedded resource (not JSON string)
public enum ViaVeredaData {
    public static var forms: [GeneratedForm] {
        // Load from binary resource embedded in framework
    }
}
```

Use Xcode's asset catalog or bundle resource for the actual data in an efficient format (binary plist, protobuf, flatbuffers).

**Pros:** Clean separation, can use optimal format
**Cons:** Requires bundle resource, not pure code generation

## Measurements Needed

Before trying more solutions, we should measure:

1. **Baseline compile time** for different array sizes (100, 1000, 5000, 10000 elements)
2. **Memory usage** at each size
3. **Identify the threshold** where it becomes problematic
4. **Test split files approach** - does 10 files of 1000 elements compile in reasonable time?

## Recommendation

**Try approach #1 (split files) first** - it's the simplest and most likely to work. If the compiler can handle 1000-element arrays quickly, splitting into ~15-20 files should solve the problem.

If that doesn't work, **try approach #4 (string tables)** - trading some runtime parsing for compile-time simplicity.

## Implemented Solution: Chunked Builder Pattern

Instead of generating one massive array literal or using base64+JSON, we generate many small chunk functions:

```swift
// Each chunk builds ~500 items (isolated type-checking scope)
private func _makeFormsChunk0() -> [GeneratedForm] {
    [
        GeneratedForm(id: "ser-presente-1s", lemma: "ser", ...),
        GeneratedForm(id: "ser-presente-3s", lemma: "ser", ...),
        // ~500 items
    ]
}
private func _makeFormsChunk1() -> [GeneratedForm] { ... }

// Lazily assembled at first access
public static let forms: [GeneratedForm] = {
    var result: [GeneratedForm] = []
    result.reserveCapacity(12283)
    result.append(contentsOf: _makeFormsChunk0())
    result.append(contentsOf: _makeFormsChunk1())
    // ...
    return result
}()
```

**Results:**
- Compile time: ~53 seconds (was OOM/killed)
- Runtime: Near-instant (no JSON parsing, just memory allocation)
- Single generated file: No need to manage 20+ split files

**Implementation:** `Packages/ViaVeredaDataGen/Sources/ViaVeredaDataGenLib/CodeEmitter.swift`

## References

- Swift compiler array literal issues: https://github.com/apple/swift/issues/45295
- Similar discussion: https://forums.swift.org/t/compile-time-issues-with-large-arrays/
- Binary plist format: https://medium.com/@karaiskc/understanding-apples-binary-property-list-format-281e6da00dbd
