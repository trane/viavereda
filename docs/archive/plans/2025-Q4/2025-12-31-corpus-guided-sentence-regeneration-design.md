# Corpus-Guided Sentence Regeneration System

**Date:** 2025-12-31  
**Status:** Approved Design  
**Author:** AI Assistant + Andrew Kuhnhausen

## Problem Statement

The current sentence generation system produces generic, repetitive sentences with several quality issues:

1. **Verb placement monotony** - Most sentences place the verb in positions 1-3, but natural Portuguese (especially complex tenses) frequently uses later placement in subordinate clauses
2. **Insufficient sentence length** - Some sentences have fewer than 7 words (e.g., "Ligarei quando ____ para casa.")
3. **Trigger word saturation** - For subjunctive tenses, over 50% of sentences use "quando" while other valid triggers ("caso", "se", "assim que") are under-represented
4. **Generic vocabulary** - Sentences lack cultural context and Brazilian Portuguese authenticity
5. **Missing regência demonstrations** - Verbs with multiple preposition patterns (like "assistir a" vs "assistir —") don't have adequate coverage

## Goals

Build a smart regeneration system that:

- **Fixes** broken sentences (too short, trigger word violations)
- **Enhances** existing sentences (adds variety without discarding what works)
- **Guides** generation using a structured corpus of linguistic patterns
- **Provides** visibility into changes through file-based review system
- **Leverages** existing local LLM infrastructure (no major rewrites)

## Solution Architecture

### Three-Component System

```
┌─────────────────────┐
│ Quality Analyzer    │ ← Scans sentences, identifies issues
└──────────┬──────────┘
           │
           ▼
┌─────────────────────┐
│ Corpus-Guided       │ ← Generates with linguistic constraints
│ Generator           │
└──────────┬──────────┘
           │
           ▼
┌─────────────────────┐
│ Decision Engine     │ ← Replace vs Add logic
└──────────┬──────────┘
           │
           ▼
    Backup + Review
```

**1. Quality Analyzer**

Identifies sentences needing attention:
- Length < 7 words → **replace**
- Trigger word > quota (e.g., "quando" > 25%) → **replace**
- Verb placement monotony (>70% early for complex tenses) → **add** variety
- Missing regência coverage → **add** demonstrations

**2. Corpus-Guided Generator**

Uses structured corpus to guide LLM generation:
- Samples trigger words respecting weight/quota distributions
- Enforces verb placement ratios (tense-aware)
- Includes regência patterns with appropriate frequency
- Injects cultural context based on CEFR level

**3. Decision Engine**

Applies rules:
- **Replace if:** too short OR trigger saturation
- **Add if:** need placement variety OR regência coverage OR better distribution
- **Limit:** max 10 sentences per lemma×tense combination
- **Backup:** creates file-based backups before changes

## Data Structures

### Corpus Structure

```typescript
interface SentenceGenerationCorpus {
  version: string;
  lastUpdated: string;
  
  globalRegencia: {
    [lemma: string]: {
      prepositions: string[];           // ["de"], ["a", "—"], etc.
      meaningByPreposition?: {          // Optional semantic distinctions
        [prep: string]: string;
      };
    };
  };
  
  tenses: {
    [tenseId: string]: {
      triggers?: TriggerPhrase[];       // For subjunctive, conditional
      regenciaPatterns?: RegenciaPattern[];
      grammaticalPatterns?: GrammaticalPattern[];  // For infinitives
      verbPlacement?: {
        early: number;    // 0.0-1.0 (percentage with verb in words 1-3)
        late: number;     // 0.0-1.0 (percentage with verb in words 4+)
      };
      culturalGuidance?: {
        [cefrLevel: string]: {
          themes?: string[];              // ["burocracia", "trânsito", "restaurante"]
          colloquialConnectors?: string[]; // ["Aí", "Então", "Viu?"] - connectors, not just tags
          avoidPhrases?: string[];
        };
      };
    };
  };
}

interface TriggerPhrase {
  phrase: string;       // "quando", "se", "caso"
  weight: number;       // Selection probability (0.0-1.0)
  maxQuota: number;     // Maximum percentage of sentences (0.0-1.0)
  examples?: string[];  // Example sentence patterns
}
```

**Example Corpus Entry:**

```json
{
  "tenses": {
    "futuro-do-subjuntivo": {
      "triggers": [
        {"phrase": "quando", "weight": 0.20, "maxQuota": 0.25},
        {"phrase": "se", "weight": 0.18, "maxQuota": 0.25},
        {"phrase": "caso", "weight": 0.12, "maxQuota": 0.20},
        {"phrase": "assim que", "weight": 0.10, "maxQuota": 0.15}
      ],
      "verbPlacement": {"early": 0.40, "late": 0.60},
      "culturalGuidance": {
        "A2": {
          "themes": ["família", "casa", "comida", "escola"],
          "colloquialConnectors": ["então", "aí"]
        },
        "B1": {
          "themes": ["trabalho", "viagem", "saúde", "burocracia", "transporte"],
          "colloquialConnectors": ["aí", "então", "né", "tá bom"]
        },
        "B2": {
          "themes": ["política", "economia", "meio ambiente", "trânsito", "restaurante", "burocracia"],
          "colloquialConnectors": ["aí", "então", "viu?", "né", "pô"]
        }
      }
    }
  },
  "globalRegencia": {
    "gostar": {
      "prepositions": ["de"]
    },
    "assistir": {
      "prepositions": ["a", "—"],
      "meaningByPreposition": {
        "a": "to watch",
        "—": "to assist/help"
      }
    }
  }
}
```

**Rationale for Cultural Themes:**

The Subjunctive mood is frequently used in specific social contexts:
- **Burocracia** - Requests and requirements ("Preciso que você assine...", "É necessário que eles apresentem...")
- **Trânsito/Transporte** - Complaints and uncertainty ("Espero que o ônibus chegue...", "Duvido que haja estacionamento...")
- **Restaurante/Comida** - Requests and suggestions ("Sugiro que você prove...", "Quero que me tragam...")
- **Trabalho** - Conditional scenarios ("Caso você precise...", "Quando eu terminar...")
- **Saúde** - Wishes and concerns ("Tomara que você melhore...", "É importante que descanse...")

These themes naturally elicit Subjunctive usage in authentic Brazilian Portuguese conversations.

**Colloquial Connectors:**

Rather than just adding tags like "né" or "tá", we guide the LLM to use connectors that structure sentences naturally:
- **Aí** (Then) - Sequential actions: "Aí quando você chegar, me liga"
- **Então** (So) - Logical consequence: "Então se ele vier, vamos sair"
- **Viu?** (See?) - Confirmation marker: "Avisa quando terminar, viu?"
- **Né** - Tag question: "É melhor que espere, né?"
- **Pô** - Expressive marker (B2+): "Pô, tomara que dê certo!"

### Backup Structure

File-based backups for git-friendly review:

```
Data/source/sentences/.backups/
└── 2025-12-31-regeneration-001/
    ├── manifest.json
    ├── replacements/
    │   ├── voltar-futuro-continuo-do-subjuntivo-ligarei-001.json
    │   └── dar-futuro-continuo-do-subjuntivo-quando-042.json
    └── additions/
        ├── gostar-presente-regencia-de-003.json
        └── assistir-presente-regencia-a-004.json
```

**Individual Backup File:**

```json
{
  "sentenceId": "voltar-futuro-continuo-do-subjuntivo-ligarei-001",
  "reason": "too-short",
  "details": {"wordCount": 5, "minRequired": 7},
  "original": {
    "template": "Ligarei quando ____ para casa.",
    "blanks": [...],
    "vocabLevel": "A2"
  },
  "new": {
    "template": "Vou ligar para você assim que ____ para casa depois do trabalho.",
    "blanks": [...],
    "vocabLevel": "A2",
    "metadata": {
      "corpusGuidance": {
        "selectedTrigger": "assim que",
        "triggerWeight": 0.10,
        "verbPlacement": "late",
        "wordPosition": 7
      }
    }
  }
}
```

**Review Workflow:**

```bash
# Interactive review
node review-regeneration.ts

# User decisions:
# [a]ccept → delete backup file (new sentence stays)
# [r]eject → restore original, delete new & backup
# [s]kip → leave for later review
# [q]uit → exit, resume later

# When directory is empty → mark run as approved
```

## Prompt Engineering

### Critical Strategy: Deterministic Blank Replacement

**The Problem:** LLMs are unreliable at placing specific character sequences like `____` in grammatically correct positions. They hallucinate answers inside blanks or place them in wrong clauses.

**The Solution:** Never ask the LLM to generate `____`. Instead:

1. **LLM generates complete sentence** using the actual conjugated verb form (e.g., "fizer")
2. **TypeScript finds and replaces** the verb form with `____` deterministically
3. **Validation ensures** the verb appears in the correct context

**This applies to ALL sentence generation:**
- Initial generation (`generate-sentences.ts`)
- Corpus-guided regeneration (new system)
- Validation and fixing (`validate-and-fix.ts`)

### Universal Blank Replacement Implementation

```typescript
/**
 * Core post-processing: Extract verb form and replace with blank
 * Used by ALL sentence generation paths
 */
function extractAndReplaceVerb(
  sentence: string,
  targetForm: string,
  context?: { triggerWord?: string; tenseConfig?: TenseCorpus }
): { template: string; metadata: BlankMetadata } {
  
  // Find the target verb form (case-insensitive, punctuation-tolerant)
  const words = sentence.split(/\s+/);
  const verbIndex = words.findIndex(w => 
    w.toLowerCase().replace(/[,.:;!?]/g, '') === targetForm.toLowerCase()
  );
  
  if (verbIndex === -1) {
    throw new Error(
      `Generated sentence missing target verb form: ${targetForm}\n` +
      `Sentence: ${sentence}`
    );
  }
  
  // Replace with blank
  const template = words.map((w, i) => 
    i === verbIndex ? '____' : w
  ).join(' ');
  
  // Extract metadata for validation
  const metadata = {
    verbPosition: verbIndex + 1,
    wordCount: words.length,
    triggerWord: context?.triggerWord || detectTriggerWord(sentence, context?.tenseConfig),
    clausePosition: analyzeClausePlacement(sentence, verbIndex, context?.tenseConfig)
  };
  
  return { template, metadata };
}

/**
 * Validation: Ensure verb placement meets corpus requirements
 */
function validateVerbPlacement(
  template: string,
  metadata: BlankMetadata,
  config?: TenseCorpus
): void {
  
  // Universal checks
  if (metadata.wordCount < 7) {
    throw new Error(`Sentence too short: ${metadata.wordCount} words (minimum 7)`);
  }
  
  // Corpus-specific checks
  if (config?.triggers && metadata.triggerWord) {
    const clauseAfterTrigger = extractClauseAfterTrigger(template, metadata.triggerWord);
    if (!clauseAfterTrigger.includes('____')) {
      throw new Error(
        `Verb not in clause introduced by "${metadata.triggerWord}"\n` +
        `Template: ${template}`
      );
    }
  }
  
  if (config?.verbPlacement) {
    const isEarly = metadata.verbPosition <= 3;
    // Allow some tolerance, but enforce general distribution
    if (config.verbPlacement.late > 0.6 && isEarly && Math.random() > 0.3) {
      throw new Error(`Verb placement too early for this tense (position ${metadata.verbPosition})`);
    }
  }
}
```

### Adaptation Strategy for Existing Code

**Update `buildLocalPrompt()` to generate complete sentences:**

```typescript
export function buildLocalPrompt(
  representativeForms: FormWithLemma[],
  formsForPrompt: Array<{...}>,
  corpusConfig?: TenseCorpus,      // NEW: Optional
  currentStats?: UsageStats         // NEW: Optional
): { prompt: string; systemPrompt: string } {
  
  const targetForm = formsForPrompt[0].form;  // e.g., "fizer"
  
  // NEW: Inject corpus-specific guidance
  let corpusGuidance = '';
  if (corpusConfig) {
    corpusGuidance = buildCorpusGuidance(formsForPrompt[0], corpusConfig, currentStats);
  }
  
  const prompt = `Generate exactly ONE natural Brazilian Portuguese sentence using the verb form [${targetForm}].

${corpusGuidance}  // ← Corpus guidance inserted here

CEFR Level Guidance:
...`;
  
  return { prompt, systemPrompt };
}

/**
 * Updated generation flow with deterministic blanking
 */
async function generateSentenceWithBlanking(
  form: FormData,
  corpusConfig?: TenseCorpus,
  stats?: UsageStats
): Promise<SentenceData> {
  
  // Step 1: Generate complete sentence with actual verb form
  const prompt = buildLocalPrompt(
    representativeForms,
    formsForPrompt,
    corpusConfig,
    stats
  );
  
  const completeSentence = await generateSentence(prompt);
  
  // Step 2: Deterministic blank replacement
  const { template, metadata } = extractAndReplaceVerb(
    completeSentence,
    form.form,
    { tenseConfig: corpusConfig }
  );
  
  // Step 3: Validate (throws on failure, triggering retry)
  validateVerbPlacement(template, metadata, corpusConfig);
  
  // Step 4: Build sentence data
  return {
    template,
    blanks: [{
      correctAnswer: form.form,
      position: metadata.verbPosition,
      // ... other blank data
    }],
    metadata: {
      ...metadata,
      corpusGuidance: corpusConfig ? {
        selectedTrigger: metadata.triggerWord,
        verbPlacement: metadata.verbPosition <= 3 ? 'early' : 'late'
      } : undefined
    }
  };
}
```

### Corpus Guidance Builder

```typescript
function buildCorpusGuidance(form, config, stats): string {
  const sections = [];
  
  // 1. Trigger word requirement
  if (config.triggers) {
    const { trigger, category } = selectUnderUsedTrigger(config.triggers, stats);
    const semanticContext = getSemanticContext(category);
    
    sections.push(`
TRIGGER WORD REQUIREMENT:
- Start the dependent clause with: "${trigger.phrase}"
- Semantic context: ${semanticContext}
- Example: "${trigger.phrase} você ${form.form} isso..."
- The verb form [${form.form}] MUST appear in the clause introduced by "${trigger.phrase}"
- This trigger is currently under-represented`);
  }
  
  // 2. Regência requirement
  const regencia = getRegenciaForVerb(form.lemma, config);
  if (regencia && regencia.prepositions.length > 0) {
    // Rotate through all preposition patterns to ensure coverage
    const existingSentences = stats.getSentencesForLemma(form.lemma, form.tenseId);
    const selectedPrep = regencia.prepositions[existingSentences.length % regencia.prepositions.length];
    
    if (selectedPrep !== '—') {
      const meaning = regencia.meaningByPreposition?.[selectedPrep] || '';
      sections.push(`
REGÊNCIA REQUIREMENT:
- Verb "${form.lemma}" (as [${form.form}]) MUST be followed by: ${selectedPrep}
- Pattern: ${form.form} ${selectedPrep} [object]${meaning ? `\n- Meaning: ${meaning}` : ''}
- Example: "...quando você ${form.form} ${selectedPrep} casa"`);
    } else {
      // Direct object (no preposition)
      const meaning = regencia.meaningByPreposition?.['—'] || '';
      sections.push(`
REGÊNCIA REQUIREMENT:
- Verb "${form.lemma}" (as [${form.form}]) takes a DIRECT OBJECT (no preposition)
- Pattern: ${form.form} [direct object]${meaning ? `\n- Meaning: ${meaning}` : ''}
- Example: "...quando você ${form.form} alguém"`);
    }
  }
  
  // 3. Sentence structure (for late position)
  if (shouldUseLatePosition(config.verbPlacement, stats)) {
    sections.push(`
SENTENCE STRUCTURE:
- Create a complex sentence with a dependent clause
- Start the dependent clause with "${trigger.phrase}"
- Place the verb [${form.form}] in the MIDDLE of that clause (not immediately after the trigger)
- The main clause can come before or after the dependent clause`);
  } else {
    sections.push(`
SENTENCE STRUCTURE:
- Create a sentence where the dependent clause with "${trigger.phrase}" comes early
- The verb [${form.form}] should appear within the first 3-4 words`);
  }
  
  // 4. Cultural context
  const cultural = config.culturalGuidance?.[form.cefrLevel];
  if (cultural?.themes) {
    const theme = randomSelect(cultural.themes);
    const connector = cultural.colloquialConnectors ? 
      randomSelect(cultural.colloquialConnectors) : null;
    
    sections.push(`
CULTURAL CONTEXT:
- Create sentence about: ${theme}
- Use authentic Brazilian Portuguese vocabulary${connector ? `\n- Consider using the connector "${connector}" if it fits naturally` : ''}
- Note: Subjunctive often appears in requests, complaints, and uncertainty - common in service scenarios`);
  }
  
  return sections.join('\n');
}
```

**Benefits:**
- **Eliminates LLM blank placement errors** - TypeScript does the replacement
- **Clear failure mode** - If verb missing, error is explicit (not malformed sentence)
- **Universal pattern** - Same approach for all generation paths
- **Retry-friendly** - Failed validations trigger regeneration with same constraints
- **Backward compatible** - Works without corpus (optional parameters)
- **Incremental** - Add corpus features one at a time

## Implementation Plan

### Phase 1: Foundation (4-6 hours)

Build infrastructure without generation:

**Scripts:**
- `parse-regencia-html.ts` - Extract verb→preposition mappings from cached HTML
  - Output: `Data/intermediate/regencia-staging.json` (NOT production)
  - Format: Same as production, but unvetted
- `update-lemma-regencia.ts` - Populate `regencia` arrays in lemma files from **production only**
- `bootstrap-corpus.ts` - Analyze existing sentences, generate baseline corpus
  - **CRITICAL:** Must include fallback defaults for tenses with no existing data
  - Example: If no Futuro do Subjuntivo sentences exist, use hardcoded "quando" as fallback
- `corpus-types.ts` - TypeScript definitions

**Regência Whitelist Flow:**

```typescript
/**
 * Phase 1: Auto-parse all verbs to staging
 * Output: Data/intermediate/regencia-staging.json
 */
async function parseRegenciaToStaging(): Promise<void> {
  const allVerbs = await parseRegenciaHTML('Data/cache/regencia-verbal.html');
  
  // Save everything to staging (unvetted)
  await writeJSON('Data/intermediate/regencia-staging.json', {
    version: '1.0',
    lastUpdated: new Date().toISOString(),
    note: 'AUTO-GENERATED - Review before promoting to production',
    verbs: allVerbs
  });
  
  console.log(`✓ Extracted ${Object.keys(allVerbs).length} verbs to staging`);
  console.log('Review Data/intermediate/regencia-staging.json');
  console.log('Manually copy Top 50 verbs to Data/source/regencia-production.json');
}

/**
 * Usage in pipeline: Only load production data
 */
function loadRegenciaForGeneration(): GlobalRegencia {
  // ONLY load vetted production file
  return loadJSON('Data/source/regencia-production.json').verbs;
}

/**
 * Bootstrap with fallback defaults
 */
function bootstrapCorpusWithDefaults(): SentenceGenerationCorpus {
  const existing = analyzeExistingSentences();
  45 verbs
2. Included allfaults for tenses with no data
  const fallbacks = {
    'futuro-do-subjuntivo': {
      triggers: [{phrase: 'quando', weight: 1.0, maxQuota: 0.30}],
      verbPlacement: {early: 0.40, late: 0.60}
    },
    'presente-do-subjuntivo': {
      triggers: [{phrase: 'que', weight: 1.0, maxQuota: 0.30}],
      verbPlacement: {early: 0.60, late: 0.40}
    },
    'preterito-imperfeito-do-subjuntivo': {
      triggers: [{phrase: 'se', weight: 1.0, maxQuota: 0.40}],
      verbPlacement: {early: 0.50, late: 0.50}
    }
  };
  
  // Merge existing data with fallbacks
  const tenses = {};
  for (const [tenseId, fallback] of Object.entries(fallbacks)) {
    tenses[tenseId] = existing[tenseId] || fallback;
  }
  
  return {
    version: '1.0-bootstrap',
    lastUpdated: new Date().toISOString(),
    globalRegencia: {},
    tenses
  };
}
```

**Manual Review Checklist:**
1. ✅ COMPLETED: Created `Data/source/regencia-production.json` with 12 verbs
2. Included only verbs from the 150-verb corpus that require prepositions
3. Verified patterns are modern Brazilian Portuguese
4. Note: Semantic distinctions (`meaningByPreposition`) omitted per design decision (not needed for sentence generation)

**Special Validation Focus:**

Certain triggers are particularly challenging for LLMs and require manual review:
- **"sem que"** - Often placed at sentence start (poetic/archaic) instead of mid-sentence
  - ✓ Correct: "Ele saiu sem que ninguém percebesse"
  - ✗ Wrong: "Sem que você vá, não consigo continuar" (archaic)
- **"para que"** - Similar issue, should typically appear mid-sentence
  - ✓ Correct: "Vou explicar para que você entenda"
  - ✗ Wrong: "Para que todos saibam, vou anunciar" (overly formal)

During Phase 2 manual curation, pay extra attention to sentences using these triggers.

**Deliverable:** Regência data in lemmas + auto-generated baseline corpus + vetted production regência

### Phase 2: Corpus Curation (2-3 hours)

Manual review and editing:

**Tasks:**
- Review `auto-generated-baseline.json`
- Create production `sentence-generation-corpus.json`
- Curate top 5 tenses (especially problematic ones)
- Add top 20 verbs to `globalRegencia`
- Add cultural themes for A1-B2
- Create `corpus-loader.ts` and `validate-corpus.ts`

**Deliverable:** Production-ready corpus configuration

### Phase 3: Analysis System (2-3 hours)

Build quality metrics:

**Scripts:**
- `sentence-analyzer.ts` - Shared analysis utilities
- `analyze-sentences.ts` - Comprehensive quality report

**Output:** `Data/analysis/sentence-quality-report.json` showing:
- Trigger word distributions
- Sentences too short
- Verb placement statistics
- Regência coverage gaps
- Recommended actions (replace/add)

**Deliverable:** Clear picture of current sentence quality

### Phase 4: Regeneration Engine (6-8 hours)

Core regeneration logic:

**Scripts:**
- Update `generate-sentences.ts` - Add corpus parameters to `buildLocalPrompt()`
- `regeneration-engine.ts` - Core replace/add logic
- `regenerate-sentences.ts` - Main CLI with `--analyze` and `--execute` modes

**Features:**
- Corpus-guided prompt generation
- Smart decision engine (replace vs add)
- File-based backup creation
- Manifest generation

**Deliverable:** Working regeneration system

### Phase 5: Review System (3-4 hours)

Interactive quality control:

**Scripts:**
- `review-ui.ts` - CLI utilities (diffs, progress)
- `review-regeneration.ts` - Interactive review interface

**Features:**
- Side-by-side diffs
- Filter by reason (too-short, trigger-saturation, etc.)
- Bulk approve/reject
- Selective rollback
- Export markdown reports

**Deliverable:** User-friendly review workflow

### Phase 6: Production Run (1-2 hours)

Execute and validate:

**Tasks:**
- Run full regeneration on all tenses
- Review all changes interactively
- Compare before/after quality metrics
- Commit accepted changes
- Update corpus based on learnings
- Document process

**Deliverable:** Improved sentence dataset

## Success Metrics

Before vs After comparison:

**Trigger Word Distribution (futuro-do-subjuntivo):**
- Before: quando 52%, se 18%, caso 8%, others 22%
- After: quando 24%, se 22%, caso 18%, assim que 12%, others 24%

**Sentence Length:**
- Before: 12 sentences < 7 words
- After: 0 sentences < 7 words

**Verb Placement (complex tenses):**
- Before: 78% early, 22% late
- After: 40% early, 60% late

**Regência Coverage (top 20 verbs):**
- Before: 45% of verbs have demonstration sentences
- After: 90% of verbs have demonstration sentences

**Cultural Context:**
- Before: Generic vocabulary only
- After: 30% of sentences include Brazilian cultural themes

## Complete Subjunctive Trigger Corpus

### Updated Type Definitions

```typescript
interface TriggerPhrase {
  phrase: string;       // "quando", "se", "caso"
  weight: number;       // Based on real Portuguese frequency (0.0-1.0)
  maxQuota: number;     // Pedagogical limit to force variety (0.0-1.0)
}

interface TriggerPhraseGroup {
  temporal?: TriggerPhrase[];
  conditional?: TriggerPhrase[];
  conditional_counterfactual?: TriggerPhrase[];
  concessive?: TriggerPhrase[];
  purpose?: TriggerPhrase[];
  wishes_probability?: TriggerPhrase[];
  wishes_regret?: TriggerPhrase[];
  impersonal_expressions?: TriggerPhrase[];
  privative?: TriggerPhrase[];
  relative_indefinite?: TriggerPhrase[];
  past_volition_influence?: TriggerPhrase[];
  comparative_hypothetical?: TriggerPhrase[];
}
```

**Design Principles:**
- **weight** = Real Brazilian Portuguese frequency from corpus data
- **maxQuota** = Pedagogical constraint to force variety
- Common triggers (quando, se) get high weight but moderate quota
- Triggers grouped by semantic category for balanced coverage

### Futuro do Subjuntivo

```json
{
  "futuro-do-subjuntivo": {
    "triggers": {
      "temporal": [
        {"phrase": "quando", "weight": 0.30, "maxQuota": 0.25},
        {"phrase": "assim que", "weight": 0.15, "maxQuota": 0.15},
        {"phrase": "logo que", "weight": 0.08, "maxQuota": 0.12},
        {"phrase": "depois que", "weight": 0.10, "maxQuota": 0.12},
        {"phrase": "enquanto", "weight": 0.08, "maxQuota": 0.10},
        {"phrase": "sempre que", "weight": 0.08, "maxQuota": 0.10}
      ],
      "conditional": [
        {"phrase": "se", "weight": 0.35, "maxQuota": 0.30},
        {"phrase": "mesmo se", "weight": 0.05, "maxQuota": 0.10}
      ],
      "relative_indefinite": [
        {"phrase": "quem", "weight": 0.08, "maxQuota": 0.15},
        {"phrase": "onde", "weight": 0.05, "maxQuota": 0.10},
        {"phrase": "como", "weight": 0.05, "maxQuota": 0.10},
        {"phrase": "o que", "weight": 0.05, "maxQuota": 0.10}
      ]
    },
    "verbPlacement": {"early": 0.30, "late": 0.70}
  }
}
```

**Grammatical Notes:**
- **se** (not caso) triggers Futuro do Subjuntivo in conditional contexts
- **quando** dominates temporals but capped at 25% for pedagogical variety
- **relative_indefinite** category essential for advanced usage (quem, onde, como, o que)
- Dependent clauses often come first → 70% late verb placement

### Presente do Subjuntivo

```json
{
  "presente-do-subjuntivo": {
    "triggers": {
      "purpose": [
        {"phrase": "para que", "weight": 0.18, "maxQuota": 0.20},
        {"phrase": "a fim de que", "weight": 0.05, "maxQuota": 0.08}
      ],
      "conditional": [
        {"phrase": "caso", "weight": 0.15, "maxQuota": 0.18},
        {"phrase": "contanto que", "weight": 0.05, "maxQuota": 0.08},
        {"phrase": "desde que", "weight": 0.08, "maxQuota": 0.12},
        {"phrase": "a menos que", "weight": 0.05, "maxQuota": 0.08},
        {"phrase": "a não ser que", "weight": 0.05, "maxQuota": 0.08}
      ],
      "concessive": [
        {"phrase": "embora", "weight": 0.12, "maxQuota": 0.15},
        {"phrase": "mesmo que", "weight": 0.08, "maxQuota": 0.12},
        {"phrase": "ainda que", "weight": 0.04, "maxQuota": 0.08},
        {"phrase": "por mais que", "weight": 0.04, "maxQuota": 0.08},
        {"phrase": "nem que", "weight": 0.02, "maxQuota": 0.05}
      ],
      "temporal": [
        {"phrase": "antes que", "weight": 0.08, "maxQuota": 0.12},
        {"phrase": "até que", "weight": 0.06, "maxQuota": 0.10}
      ],
      "privative": [
        {"phrase": "sem que", "weight": 0.05, "maxQuota": 0.08}
      ],
      "wishes_probability": [
        {"phrase": "talvez", "weight": 0.10, "maxQuota": 0.15},
        {"phrase": "tomara que", "weight": 0.10, "maxQuota": 0.15}
      ],
      "impersonal_expressions": [
        {"phrase": "é bom que", "weight": 0.04, "maxQuota": 0.08},
        {"phrase": "é importante que", "weight": 0.04, "maxQuota": 0.08},
        {"phrase": "é possível que", "weight": 0.04, "maxQuota": 0.08}
      ]
    },
    "verbPlacement": {"early": 0.60, "late": 0.40}
  }
}
```

**Grammatical Notes:**
- **caso** (not se) triggers Presente do Subjuntivo in conditionals
- **tomara que** exclusively uses Present (not Imperfect) for future hope
- **impersonal_expressions** replace vague "que" with specific contexts
- **antes que** takes Present (event hasn't happened), **depois que** takes Future
- **nem que** for high-emotion concessive expressions common in speech

### Pretérito Imperfeito do Subjuntivo

```json
{
  "preterito-imperfeito-do-subjuntivo": {
    "triggers": {
      "conditional_counterfactual": [
        {"phrase": "se", "weight": 0.40, "maxQuota": 0.35},
        {"phrase": "caso", "weight": 0.08, "maxQuota": 0.12},
        {"phrase": "mesmo se", "weight": 0.05, "maxQuota": 0.10}
      ],
      "past_volition_influence": [
        {"phrase": "queria que", "weight": 0.15, "maxQuota": 0.20},
        {"phrase": "pediu que", "weight": 0.08, "maxQuota": 0.15},
        {"phrase": "duvidava que", "weight": 0.05, "maxQuota": 0.10},
        {"phrase": "era bom que", "weight": 0.04, "maxQuota": 0.08}
      ],
      "comparative_hypothetical": [
        {"phrase": "como se", "weight": 0.15, "maxQuota": 0.20}
      ],
      "concessive": [
        {"phrase": "mesmo que", "weight": 0.06, "maxQuota": 0.10},
        {"phrase": "ainda que", "weight": 0.04, "maxQuota": 0.08},
        {"phrase": "por mais que", "weight": 0.04, "maxQuota": 0.08}
      ],
      "wishes_regret": [
        {"phrase": "quem dera", "weight": 0.08, "maxQuota": 0.12},
        {"phrase": "oxalá", "weight": 0.01, "maxQuota": 0.02}
      ]
    },
    "verbPlacement": {"early": 0.50, "late": 0.50}
  }
}
```

**Grammatical Notes:**
- **se** + Imperfect Subjunctive = "second conditional" (counterfactual)
- **past_volition_influence** essential for sequence of tenses (queria que → ficasse)
- **como se** is definitive unreal comparator (fala como se fosse líder)
- **quem dera** (not "quem dera que") is colloquial Brazilian standard
- **oxalá** rare/literary in Brazil (minimal weight 0.01)
- **tomara que** NOT used with Imperfect (exclusively Present Subjunctive)

### Implementation Algorithm

```typescript
function selectTriggerAndBuildPrompt(
  tenseCorpus: TenseCorpus,
  stats: UsageStats,
  form: FormData
): { trigger: TriggerPhrase; category: string; promptAddition: string } {
  
  // Step 1: Category-first selection (prevents semantic monotony)
  const availableCategories = Object.entries(tenseCorpus.triggers)
    .filter(([cat, _]) => stats.getCategoryUsage(cat) < CATEGORY_QUOTA)
    .map(([cat, _]) => cat);
  
  const selectedCategory = randomChoice(availableCategories);
  const categoryTriggers = tenseCorpus.triggers[selectedCategory];
  
  // Step 2: Weighted trigger selection within category
  let availableTriggers = categoryTriggers.filter(
    t => stats.getTriggerUsage(t.phrase) < t.maxQuota
  );
  
  // FALLBACK: If all triggers exceed quota, pick the least-used one
  if (availableTriggers.length === 0) {
    availableTriggers = categoryTriggers
      .map(t => ({ ...t, currentUsage: stats.getTriggerUsage(t.phrase) }))
      .sort((a, b) => a.currentUsage - b.currentUsage)
      .slice(0, 2);  // Take top 2 least-used for weighted selection
  }
  
  const selectedTrigger = weightedRandom(availableTriggers, t => t.weight);
  
  // Step 3: Position-aware prompt construction
  const semanticContext = getSemanticContext(selectedCategory);
  const placement = tenseCorpus.verbPlacement.late > 0.6 ? 'late' : 'early';
  
  const promptAddition = buildContextualPrompt(
    selectedTrigger.phrase,
    selectedCategory,
    semanticContext,
    placement
  );
  
  return { 
    trigger: selectedTrigger, 
    category: selectedCategory,
    promptAddition 
  };
}

function buildContextualPrompt(
  trigger: string,
  category: string,
  semantic: string,
  placement: 'early' | 'late',
  targetForm: string
): string {
  const structure = placement === 'early' 
    ? `Start the dependent clause with "${trigger}"`
    : `Create a complex sentence where the dependent clause begins with "${trigger}"`;
  
  // Special handling for mid-position triggers (harder for LLMs)
  const positionNote = ['sem que', 'para que', 'a fim de que'].includes(trigger)
    ? `\n- NOTE: "${trigger}" typically appears MID-SENTENCE, not at the start\n- Example structure: [main clause], ${trigger} [dependent clause with ${targetForm}]`
    : '';
  
  return `
TRIGGER REQUIREMENT:
- Trigger word: "${trigger}"
- Semantic context: ${category} (${semantic})
- Structure: ${structure}
- The verb form [${targetForm}] must appear in the dependent clause introduced by "${trigger}"${positionNote}`;
}

function getSemanticContext(category: string): string {
  const contexts = {
    'temporal': 'Time relationship - when an action occurs',
    'conditional': 'Hypothesis or condition',
    'conditional_counterfactual': 'Unreal/contrary-to-fact condition',
    'concessive': 'Contrast or opposition between ideas',
    'purpose': 'Goal or intention',
    'comparative_hypothetical': 'Unreal comparison (as if)',
    'past_volition_influence': 'Reported past command, wish, or doubt',
    'wishes_probability': 'Hope, wish, or possibility',
    'wishes_regret': 'Regret or unfulfilled wish',
    'impersonal_expressions': 'Impersonal judgment or evaluation',
    'privative': 'Absence of condition or action',
    'relative_indefinite': 'Undefined antecedent (whoever, wherever, whatever)'
  };
  return contexts[category] || 'General subjunctive usage';
}
```

**Algorithm Benefits:**
1. **Category-first selection** ensures semantic variety (temporal → concessive → conditional rotation)
2. **Position-aware prompting** respects natural syntax (sem que mid-sentence, quando at start)
3. **Semantic context injection** guides LLM to create appropriate logical relationships

**Example Prompt Generation:**

For `mesmo que` (concessive, Pretérito Imperfeito):
```
TRIGGER REQUIREMENT:
- Trigger word: "mesmo que"
- Semantic context: concessive (Contrast or opposition between ideas)
- Structure: Create a complex sentence where the dependent clause begins with "mesmo que"
- The blank (____ ) must be in the clause introduced by "mesmo que"
```

## Corpus Population Strategy

### Bootstrap Approach

**Phase 1: Auto-Extract from Existing**
```bash
node parse-regencia-html.ts      # Extract from cached HTML
node bootstrap-corpus.ts          # Analyze current sentences
```

Extracts:
- Trigger word frequencies → set initial weights
- Verb placement stats → set ratios
- Current distributions → set quotas 20% above current

**Phase 2: Manual Curation**

Edit `sentence-generation-corpus.json`:
- Add missing trigger words from grammar knowledge
- Adjust weights based on teaching goals
- Add cultural themes (start with top 5 tenses)
- ✅ COMPLETED: Populated 45 verbs in `globalRegencia`

**Phase 3: Iterative Refinement**

After each regeneration:
- Review what worked/didn't
- Adjust weights if distribution still off
- Add new triggers discovered during review
- Expand cultural themes

### Minimum Viable Corpus

Production corpus with 45 preposition-requiring verbs:

```json
{
  "globalRegencia": {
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
  },
    "participar": {"prepositions": ["de", "em"]},
    "tentar": {"prepositions": ["—"]},
    "tratar": {"prepositions": ["de
      "triggers": [
        {"phrase": "quando", "weight": 0.25, "maxQuota": 0.25},
        {"phrase": "se", "weight": 0.25, "maxQuota": 0.25},
        {"phrase": "caso", "weight": 0.15, "maxQuota": 0.20},
        {"phrase": "assim que", "weight": 0.15, "maxQuota": 0.15}
      ],
      "verbPlacement": {"early": 0.40, "late": 0.60}
    }
  }
}
```

## Decision Rules

### Replace Sentence When:

1. **Too short**: `wordCount < 7`
2. **Trigger saturation**: Sentence uses trigger that's `> maxQuota`
3. Both conditions create backup in `replacements/`

### Add Sentence When:

1. **Verb placement imbalance**: Current late% is `< target - 10%`
2. **Regência coverage gap**: Verb has preposition pattern with `< 10%` representation
3. **Trigger underuse**: Trigger has `< 80%` of target usage
4. **Cap**: Never exceed 10 sentences per lemma×tense

### Backup and Review:

1. Generate sentence with corpus guidance
2. Create backup file in appropriate directory
3. Write new sentence to `Data/source/sentences/`
4. User reviews using `review-regeneration.ts`
5. Accept → delete backup (keep new)
6. Reject → restore original, delete new & backup
7. Skip → leave for later

## Risk Mitigation

**Risk:** Local LLM ignores corpus constraints  
**Mitigation:** Validation + retry logic (max 3 attempts), explicit constraint reinforcement in prompt

**Risk:** LLM places blanks incorrectly or in wrong clause  
**Mitigation:** **ELIMINATED** - Never ask LLM to place blanks, use deterministic replacement of verb form

**Risk:** Quota deadlock (all triggers exceed maxQuota)  
**Mitigation:** Fallback to least-used triggers when filter returns empty array

**Risk:** Over-generation (too many sentences)  
**Mitigation:** Hard cap of 10 sentences per lemma×tense combination

**Risk:** Quality regression  
**Mitigation:** File-based backups + interactive review before committing

**Risk:** Corpus weights poorly calibrated  
**Mitigation:** Bootstrap from existing data with fallback defaults, iterative refinement based on results

**Risk:** Review process too tedious  
**Mitigation:** Filter by reason, bulk approve, skip/resume support

**Risk:** Dirty regência data from auto-parsing  
**Mitigation:** Staging → Production whitelist flow, manual Top 50 curation only

**Risk:** Problematic triggers like "sem que"/"para que" placed incorrectly  
**Mitigation:** Special position notes in prompts + manual validation focus during Phase 2 review

## Feedback Integration Summary

This design incorporates critical feedback from linguistic and technical review:

### Technical Refinements
1. **✅ Blanking Strategy** - LLM generates complete sentences with actual verb forms, TypeScript replaces deterministically
2. **✅ Quota Deadlock Fix** - Fallback to least-used triggers when all exceed maxQuota  
3. **✅ Regência Whitelist** - Staging → Production flow prevents archaic/confusing patterns
4. **✅ Bootstrap Fallbacks** - Default triggers ensure valid corpus on day 1

### Linguistic Polish
1. **✅ Cultural Themes** - Added "burocracia", "trânsito", "restaurante" (authentic Subjunctive contexts)
2. **✅ Colloquial Connectors** - Use "Aí", "Então", "Viu?" as sentence connectors (not just tags)
3. **✅ Prompt Refinement** - "Start dependent clause" (not "Start sentence") for late-position triggers
4. **✅ Problematic Trigger Handling** - Special position notes for "sem que"/"para que" + manual review focus
5. **✅ Regência Rotation** - Cycles through all preposition patterns to ensure coverage

## Timeline

- **Phase 1 (Foundation):** 4-6 hours
- **Phase 2 (Curation):** 2-3 hours  
- **Phase 3 (Analysis):** 2-3 hours
- **Phase 4 (Regeneration):** 6-8 hours
- **Phase 5 (Review):** 3-4 hours
- **Phase 6 (Production):** 1-2 hours

**Total:** 18-26 hours

**Recommended approach:** Complete phases 1-3 in first session (infrastructure + baseline), test thoroughly. Then phases 4-6 in second session (generation + review).

## Future Enhancements

1. **Multi-verb sentences** - Generate sentences requiring two conjugations
2. **Difficulty progression** - Gradually increase sentence complexity within CEFR level
3. **Theme clustering** - Group related sentences by topic (travel, food, sports)
4. **Learner feedback integration** - Use app analytics to identify confusing sentences
5. **Automatic corpus updates** - Learn optimal weights from accepted regenerations
6. **Cross-tense patterns** - Ensure verbs appear across multiple tenses with similar contexts

## References

- Dataset design: `docs/plans/2025-12-23-verb-dataset-design.md`
- Current generation: `scripts/generate-sentences.ts`
- Cached regência data: `Data/cache/regencia-verbal.html`
- Existing sentences: `Data/source/sentences/*.json`
