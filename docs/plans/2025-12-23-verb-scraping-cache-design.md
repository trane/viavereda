# Verb Scraping Cache Design

**Date:** 2025-12-23
**Status:** Ready for implementation

## Problem

The script `2-parse-verb-data.ts` fetches HTML from conjugacao.com.br on every run. This is slow, wasteful, and risks rate limiting. The website contains rich data (descriptions, usage notes, regência verbal, reflexive forms) we haven't captured but will need later.

## Solution

Implement an HTML caching layer that saves raw HTML from conjugacao.com.br, enabling:
- Fast subsequent runs
- Future iteration on parsing without re-scraping
- Explicit control over cache refreshes
- Preservation of all website data

## Architecture

### Flow

**Current:**
```
Verb → updateFromWebsite() → fetch HTML → parse with LLM → update verb
```

**New:**
```
Verb → updateFromWebsite() → check cache → [hit: read | miss: fetch + save] → parse with LLM → update verb
```

### Separation of Concerns

- **Cache module**: Handles HTTP requests and file I/O
- **Validation state**: Tracks conjugation quality (unchanged)
- **Main script**: Orchestrates flow, processes verbs

### Cache Strategy

- **Location:** `data/cache/` (flat structure)
- **Format:** Raw HTML files
- **Naming:** `verbo-[infinitive].html` for verbs, descriptive names for regência pages
- **Refresh:** Manual only via CLI flags
- **Rate limiting:** Parallel batches (5 concurrent) with 1s delays between batches

## Implementation

### New Module: `scripts/lib/html-cache.ts`

```typescript
// Core caching function
async function getCachedHTML(verb: string, forceRefresh: boolean): Promise<string>

// One-time regência fetch
async function fetchRegenciaPages(): Promise<void>
```

**getCachedHTML logic:**
1. Check if `data/cache/verbo-${verb}.html` exists
2. If exists AND not forceRefresh → read and return
3. If missing OR forceRefresh → fetch from website
4. On success → save to cache, return HTML
5. After 3 retries fail → throw error

**fetchRegenciaPages logic:**
1. Check if both files exist (`regencia-verbal.html`, `regencia-verbal-e-nominal.html`)
2. If both exist → return early
3. If either missing → fetch and save both (sequential, 1s delay)

### CLI Interface

```bash
# Normal run - uses cache
node 2-parse-verb-data.ts

# Force refresh all verbs
node 2-parse-verb-data.ts --force-refresh

# Force refresh specific verbs
node 2-parse-verb-data.ts --force-refresh=poder,sentar,ir
```

### Integration Points

**1. CLI parsing (top of 2-parse-verb-data.ts):**
- Parse `--force-refresh` argument
- Build set of verbs to refresh, or 'all'

**2. Early initialization:**
- Call `fetchRegenciaPages()` at start of `parseVerbData()`
- Ensures regência data available before processing verbs

**3. Modify updateFromWebsite:**
- Add `forceRefresh: boolean` parameter
- Replace `fetch(url)` with `getCachedHTML(verb.infinitive, forceRefresh)`

**4. Batch processing:**
- Determine per-verb refresh flag: `forceRefreshVerbs === 'all' || forceRefreshVerbs.has(verb)`
- Pass to `updateFromWebsite(verb, shouldRefresh)`

## Error Handling

**Network failures:**
- Retry 3 times with exponential backoff (existing pattern)
- When retries exhaust, throw error
- Mark verb `needsManualReview` in validation state
- Create no cache file

**Corrupted cache:**
- Malformed HTML fails LLM parsing
- Existing error handling catches this
- Marks `needsManualReview`
- User re-fetches with `--force-refresh=verb`

**Rate limiting:**
- Parallel batches (5 concurrent) should avoid triggering limits
- Exponential backoff handles temporary 429s
- If persistent, fails same as network error

**Cache directory missing:**
- `ensureDir('../data/cache')` creates it at startup

**Script interruption:**
- Partial cache is fine
- Next run continues from where it left off
- Cache check is per-verb

## Logging

**Startup banner:**
```
Updating conjugations from conjugacao.com.br...
Cache strategy: Using cached HTML when available
Force refresh: [all verbs | 3 verbs (poder, sentar, ir) | none]
```

**Per-verb status:**
```
📦 Using cached HTML (use --force-refresh to update)
🌐 Fetching from conjugacao.com.br (cache miss)...
🌐 Fetching from conjugacao.com.br (forced refresh)...
💾 Cached HTML saved
```

**Regência pages:**
```
Fetching regência verbal pages...
  📦 regencia-verbal.html (cached)
  📦 regencia-verbal-e-nominal.html (cached)
  ✓ Regência pages ready
```

**Summary:**
```
✓ Updates complete: 5 updated, 2 need manual review, 143 from cache
```

## Files Changed

**Created:**
- `scripts/lib/html-cache.ts` (~150 lines)
- `data/cache/` directory (auto-created)

**Modified:**
- `scripts/2-parse-verb-data.ts` (~70 lines changed)

## Testing

1. Run with empty cache → should fetch and cache all 150 verbs + 2 regência pages
2. Run again → should use cache (fast, no fetches)
3. Run `--force-refresh` → should re-fetch all
4. Run `--force-refresh=ser,estar` → should only re-fetch those 2
5. Delete a cache file, run again → should fetch only missing file
6. Simulate network failure → should mark for manual review, continue with other verbs

## Backward Compatibility

- Existing `intermediate-verbs.json` and `validation-state.json` remain unchanged
- Script runs faster but behaves identically
- No migration needed

## Future Enhancements Enabled

With cached HTML, we can later:
- Parse verb metadata (transitivity, syllable division, irregularity notes)
- Extract usage notes and common errors
- Capture reflexive form conjugations
- Parse related verbs
- Extract regência verbal data
- Analyze website changes over time
- Experiment with different LLM prompts without re-scraping
