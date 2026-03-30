# Regência Data Pipeline

**Date:** 2025-12-31  
**Status:** Approved Design  
**Dependencies:** None  
**Estimated Time:** 4-6 hours

## Problem Statement

Portuguese verbs require specific prepositions (regência verbal), and learners need to see these patterns in sentences. Currently:

1. **No structured regência data** - We have cached HTML from conjugacao.com.br but haven't extracted the preposition patterns
2. **No regência in lemma files** - The `Data/source/lemmas/*.json` files don't include preposition information
3. **No sentence generation guidance** - Can't generate sentences demonstrating "gostar **de**" vs "assistir **a**" patterns

**Example:**
- `gostar` requires `de` → "Gosto **de** café"
- `assistir` can use `a` (watch) or `—` (assist) → "Assisti **a** um filme" vs "Assisti o paciente"

## Goals

Build a clean pipeline to:
1. **Extract** regência patterns from cached HTML
2. **Stage** all extracted data for review (don't pollute production)
3. **Curate** a production whitelist (top 45 verbs manually vetted)
4. **Populate** lemma files with `regencia` arrays
5. **Version control** the production data for quality

## Solution Architecture

### Three-Stage Pipeline

```
┌─────────────────────┐
│ 1. Extract          │ → Auto-parse HTML → regencia-staging.json
│    (parse-regencia) │    (ALL verbs, unvetted)
└─────────────────────┘
           │
           ▼
┌─────────────────────┐
│ 2. Curate           │ → Manual review → regencia-production.json
│    (human review)   │    (Top 45 verbs only)
└─────────────────────┘
           │
           ▼
┌─────────────────────┐
│ 3. Populate         │ → Update lemma files with regencia arrays
│    (update-lemmas)  │
└─────────────────────┘
```

### Why This Flow?

**Staging → Production separation prevents:**
- Archaic patterns (e.g., "atentar sobre" instead of modern "atentar para")
- Regional variations that confuse learners
- Rare/literary uses that aren't pedagogically useful
- Bulk updates without quality review

## Data Structures

### Staging Format (`Data/intermediate/regencia-staging.json`)

```json
{
  "version": "1.0-staging",
  "lastUpdated": "2025-12-31T10:00:00Z",
  "note": "AUTO-GENERATED - Review before promoting to production",
  "source": "conjugacao.com.br cached HTML",
  "verbs": {
    "gostar": {
      "prepositions": ["de"],
      "sourceUrl": "cache/verbo-gostar.html"
    },
    "assistir": {
      "prepositions": ["a", "—"],
      "sourceUrl": "cache/verbo-assistir.html",
      "notes": "a = watch, — = assist/help"
    },
    "acreditar": {
      "prepositions": ["em"],
      "sourceUrl": "cache/verbo-acreditar.html"
    }
  }
}
```

### Production Format (`Data/source/regencia-production.json`)

```json
{
  "version": "1.0",
  "lastUpdated": "2025-12-31T12:00:00Z",
  "note": "Manually curated - safe for sentence generation",
  "verbs": {
    "gostar": {"prepositions": ["de"]},
    "assistir": {"prepositions": ["a", "—"]},
    "acreditar": {"prepositions": ["em"]},
    "chegar": {"prepositions": ["a", "em"]},
    "começar": {"prepositions": ["a", "—"]}
  }
}
```

**Design Decision: Omit semantic distinctions**
- No `meaningByPreposition` field in production
- Rationale: Sentence generation doesn't need semantic metadata
- Semantic context comes from the sentence itself
- Keeps data minimal and focused

### Lemma File Update (e.g., `Data/source/lemmas/gostar.json`)

```json
{
  "lemma": "gostar",
  "translation": "to like",
  "regencia": ["de"],  // ← NEW FIELD
  "tags": ["regular", "common"],
  "cefrLevel": "A1"
}
```

## Implementation Details

### Script 1: `parse-regencia-html.ts`

**Purpose:** Extract all verbs from cached HTML to staging

```typescript
interface RegenciaEntry {
  prepositions: string[];
  sourceUrl: string;
  notes?: string;
}

interface StagingData {
  version: string;
  lastUpdated: string;
  note: string;
  source: string;
  verbs: Record<string, RegenciaEntry>;
}

/**
 * Parse regência section from conjugacao.com.br HTML
 */
function parseRegenciaFromHTML(htmlPath: string): RegenciaEntry | null {
  const html = readFileSync(htmlPath, 'utf-8');
  
  // Look for regência section (varies by page structure)
  const regenciaSection = extractRegenciaSection(html);
  if (!regenciaSection) return null;
  
  // Extract prepositions
  const prepositions = extractPrepositions(regenciaSection);
  if (prepositions.length === 0) return null;
  
  return {
    prepositions,
    sourceUrl: path.relative('Data', htmlPath),
    notes: extractNotes(regenciaSection)
  };
}

/**
 * Process all cached HTML files
 */
async function parseAllToStaging(): Promise<void> {
  const cacheDir = 'Data/cache';
  const htmlFiles = readdirSync(cacheDir)
    .filter(f => f.startsWith('verbo-') && f.endsWith('.html'));
  
  const verbs: Record<string, RegenciaEntry> = {};
  let processed = 0;
  let found = 0;
  
  for (const file of htmlFiles) {
    const lemma = file.replace('verbo-', '').replace('.html', '');
    const entry = parseRegenciaFromHTML(path.join(cacheDir, file));
    
    processed++;
    if (entry) {
      verbs[lemma] = entry;
      found++;
    }
  }
  
  const staging: StagingData = {
    version: '1.0-staging',
    lastUpdated: new Date().toISOString(),
    note: 'AUTO-GENERATED - Review before promoting to production',
    source: 'conjugacao.com.br cached HTML',
    verbs
  };
  
  await writeJSON('Data/intermediate/regencia-staging.json', staging);
  
  console.log(`✓ Processed ${processed} files, found regência for ${found} verbs`);
  console.log(`✓ Wrote Data/intermediate/regencia-staging.json`);
  console.log('');
  console.log('Next steps:');
  console.log('1. Review Data/intermediate/regencia-staging.json');
  console.log('2. Manually copy top 45 verbs to Data/source/regencia-production.json');
  console.log('3. Run: node update-lemma-regencia.ts');
}
```

**HTML Parsing Strategy:**

The regência section appears in different formats on conjugacao.com.br:
1. Dedicated "Regência" section with bullet points
2. Usage examples with prepositions bolded
3. Table format showing verb + preposition combinations

```typescript
function extractRegenciaSection(html: string): string | null {
  // Strategy 1: Look for <h3>Regência</h3> or <h2>Regência Verbal</h2>
  const regenciaMatch = html.match(
    /<h[23][^>]*>Regência[^<]*<\/h[23]>(.*?)(?=<h[23]|$)/si
  );
  
  if (regenciaMatch) return regenciaMatch[1];
  
  // Strategy 2: Look for "Regência:" in definition lists
  const dlMatch = html.match(
    /<dt[^>]*>Regência[^<]*<\/dt>\s*<dd[^>]*>(.*?)<\/dd>/si
  );
  
  if (dlMatch) return dlMatch[1];
  
  return null;
}

function extractPrepositions(section: string): string[] {
  const prepositions = new Set<string>();
  
  // Pattern 1: "verbo + de/a/em/etc"
  const pattern1 = section.matchAll(/\b(?:de|a|em|com|para|por|sobre|contra)\b/gi);
  for (const match of pattern1) {
    prepositions.add(match[0].toLowerCase());
  }
  
  // Pattern 2: "verbo (sem preposição)" or "transitivo direto"
  if (section.match(/sem preposição|transitivo direto/i)) {
    prepositions.add('—');
  }
  
  // Return unique, sorted
  return Array.from(prepositions).sort();
}
```

### Script 2: Manual Curation (Human Task)

**Process:**
1. Open `Data/intermediate/regencia-staging.json`
2. Identify top 45 verbs from 150-verb corpus
3. For each verb, verify:
   - Prepositions are modern Brazilian Portuguese
   - Patterns are pedagogically useful
   - No archaic/rare forms
4. Copy to `Data/source/regencia-production.json`
5. Commit to git with descriptive message

**Curation Checklist:**
- ✅ Verb is in top 150 corpus
- ✅ Preposition patterns are modern (not archaic)
- ✅ Patterns are common (not rare/literary)
- ✅ Useful for learners (not confusing edge cases)

**Production Whitelist (45 verbs):**

```json
{
  "version": "1.0",
  "lastUpdated": "2025-12-31T12:00:00Z",
  "note": "Manually curated - safe for sentence generation",
  "verbs": {
    "acreditar": {"prepositions": ["em"]},
    "aparecer": {"prepositions": ["em", "—"]},
    "aprender": {"prepositions": ["a", "—"]},
    "chegar": {"prepositions": ["a", "em"]},
    "começar": {"prepositions": ["a", "—"]},
    "concordar": {"prepositions": ["com"]},
    "consistir": {"prepositions": ["em"]},
    "contar": {"prepositions": ["com", "—"]},
    "continuar": {"prepositions": ["a", "—"]},
    "custar": {"prepositions": ["a", "—"]},
    "depender": {"prepositions": ["de"]},
    "desistir": {"prepositions": ["de"]},
    "entrar": {"prepositions": ["em"]},
    "esquecer": {"prepositions": ["de", "—"]},
    "esperar": {"prepositions": ["por", "—"]},
    "falar": {"prepositions": ["com", "de", "sobre", "em", "—"]},
    "gostar": {"prepositions": ["de"]},
    "insistir": {"prepositions": ["em"]},
    "ir": {"prepositions": ["a", "para"]},
    "lembrar": {"prepositions": ["de", "—"]},
    "ligar": {"prepositions": ["para", "—"]},
    "morar": {"prepositions": ["em"]},
    "olhar": {"prepositions": ["para", "—"]},
    "parar": {"prepositions": ["de"]},
    "participar": {"prepositions": ["de", "em"]},
    "partir": {"prepositions": ["de", "para"]},
    "passar": {"prepositions": ["por", "para", "a", "—"]},
    "pedir": {"prepositions": ["a", "—"]},
    "pensar": {"prepositions": ["em", "sobre", "—"]},
    "perguntar": {"prepositions": ["a", "—"]},
    "permitir": {"prepositions": ["a", "—"]},
    "pertencer": {"prepositions": ["a"]},
    "precisar": {"prepositions": ["de"]},
    "referir": {"prepositions": ["a", "—"]},
    "responder": {"prepositions": ["a", "—"]},
    "resultar": {"prepositions": ["em", "de"]},
    "sair": {"prepositions": ["de"]},
    "sentar": {"prepositions": ["em", "—"]},
    "servir": {"prepositions": ["para", "de", "—"]},
    "subir": {"prepositions": ["em", "a", "—"]},
    "tornar": {"prepositions": ["em", "—"]},
    "trabalhar": {"prepositions": ["em", "com", "—"]},
    "tratar": {"prepositions": ["de"]},
    "vir": {"prepositions": ["de", "a", "para"]},
    "voltar": {"prepositions": ["a", "para", "de"]}
  }
}
```

### Script 3: `update-lemma-regencia.ts`

**Purpose:** Populate lemma files with regencia arrays from production data

```typescript
interface ProductionData {
  version: string;
  lastUpdated: string;
  note: string;
  verbs: Record<string, { prepositions: string[] }>;
}

interface LemmaFile {
  lemma: string;
  translation: string;
  regencia?: string[];
  tags: string[];
  cefrLevel: string;
  [key: string]: unknown;
}

/**
 * Update all lemma files with regência data from production
 */
async function updateLemmaFiles(): Promise<void> {
  const production: ProductionData = await loadJSON('Data/source/regencia-production.json');
  const lemmasDir = 'Data/source/lemmas';
  
  let updated = 0;
  let notFound = 0;
  
  for (const [lemma, data] of Object.entries(production.verbs)) {
    const lemmaPath = path.join(lemmasDir, `${lemma}.json`);
    
    if (!existsSync(lemmaPath)) {
      console.warn(`⚠ Lemma file not found: ${lemma}.json`);
      notFound++;
      continue;
    }
    
    const lemmaFile: LemmaFile = await loadJSON(lemmaPath);
    
    // Add or update regencia field
    lemmaFile.regencia = data.prepositions;
    
    await writeJSON(lemmaPath, lemmaFile);
    updated++;
  }
  
  console.log(`✓ Updated ${updated} lemma files`);
  if (notFound > 0) {
    console.log(`⚠ ${notFound} verbs not found in lemmas directory`);
  }
  console.log('');
  console.log('Commit changes:');
  console.log('git add Data/source/lemmas/ Data/source/regencia-production.json');
  console.log('git commit -m "Add regência data to lemma files"');
}
```

## Validation

### Pre-Production Checks

Before promoting staging → production:

```typescript
function validateStagingEntry(
  lemma: string, 
  entry: RegenciaEntry
): string[] {
  const errors: string[] = [];
  
  // Must have at least one preposition
  if (entry.prepositions.length === 0) {
    errors.push(`${lemma}: No prepositions found`);
  }
  
  // Check for invalid prepositions
  const validPreps = new Set(['de', 'a', 'em', 'com', 'para', 'por', 'sobre', 'contra', '—']);
  for (const prep of entry.prepositions) {
    if (!validPreps.has(prep)) {
      errors.push(`${lemma}: Invalid preposition "${prep}"`);
    }
  }
  
  // Warn about archaic patterns (human review needed)
  const archaic = ['sobre', 'contra'];
  const hasArchaic = entry.prepositions.some(p => archaic.includes(p));
  if (hasArchaic) {
    errors.push(`${lemma}: Contains potentially archaic preposition - review carefully`);
  }
  
  return errors;
}
```

### Post-Update Validation

After updating lemma files:

```typescript
async function validateLemmaRegencia(): Promise<void> {
  const production: ProductionData = await loadJSON('Data/source/regencia-production.json');
  const lemmasDir = 'Data/source/lemmas';
  
  const errors: string[] = [];
  
  for (const [lemma, prodData] of Object.entries(production.verbs)) {
    const lemmaPath = path.join(lemmasDir, `${lemma}.json`);
    if (!existsSync(lemmaPath)) continue;
    
    const lemmaFile: LemmaFile = await loadJSON(lemmaPath);
    
    // Check regencia field exists
    if (!lemmaFile.regencia) {
      errors.push(`${lemma}: Missing regencia field`);
      continue;
    }
    
    // Check arrays match
    const prodPreps = prodData.prepositions.sort();
    const lemmaPreps = lemmaFile.regencia.sort();
    
    if (JSON.stringify(prodPreps) !== JSON.stringify(lemmaPreps)) {
      errors.push(
        `${lemma}: Regencia mismatch\n` +
        `  Production: ${prodPreps.join(', ')}\n` +
        `  Lemma file: ${lemmaPreps.join(', ')}`
      );
    }
  }
  
  if (errors.length > 0) {
    console.error('❌ Validation errors:');
    errors.forEach(e => console.error(e));
    process.exit(1);
  }
  
  console.log('✓ All lemma files match production regência data');
}
```

## Implementation Plan

### Phase 1: Extraction (1-2 hours)

**Tasks:**
- Create `scripts/parse-regencia-html.ts`
- Implement HTML parsing logic
- Test on 5-10 sample verbs
- Run full extraction
- Review `regencia-staging.json` output

**Deliverable:** `Data/intermediate/regencia-staging.json` with all verbs

### Phase 2: Curation (1-2 hours)

**Tasks:**
- Review staging data
- Identify top 45 verbs from corpus
- Verify each pattern (modern, common, useful)
- Create `Data/source/regencia-production.json`
- Commit production file

**Deliverable:** `Data/source/regencia-production.json` with 45 vetted verbs

### Phase 3: Lemma Update (1 hour)

**Tasks:**
- Create `scripts/update-lemma-regencia.ts`
- Run update script
- Validate results
- Commit updated lemma files

**Deliverable:** 45 lemma files with `regencia` arrays

### Phase 4: Validation (30 minutes)

**Tasks:**
- Run validation script
- Fix any mismatches
- Final git commit

**Deliverable:** Clean, validated regência data in version control

## Success Metrics

**Extraction:**
- Parse 100+ cached HTML files
- Extract regência for 60-80 verbs
- Zero crashes/errors

**Curation:**
- 45 verbs in production whitelist
- 100% modern Brazilian Portuguese
- Zero archaic/confusing patterns

**Lemma Updates:**
- 45 lemma files updated
- 100% match between production and lemma files
- All changes committed to git

## Future Enhancements

1. **Automated validation** - Script to check production data against grammar references
2. **Semantic metadata** - Add `meaningByPreposition` if sentence generation needs it
3. **Example sentences** - Include example usage in production data
4. **Expansion** - Add remaining verbs (50-150) after validating approach
5. **Frequency data** - Weight prepositions by usage frequency in corpus

## Notes

**Why not auto-populate everything?**
- Quality > quantity for pedagogy
- Bad preposition patterns confuse learners
- Manual review catches edge cases
- 45 verbs covers most common use cases

**Why separate staging and production?**
- Prevents polluting sentence generation with bad data
- Allows iterative review without blocking work
- Version control provides audit trail
- Easy to expand later with confidence
