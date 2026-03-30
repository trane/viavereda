# Corpus-Guided Sentence Prompting System

**Date:** 2025-12-31  
**Status:** Approved Design  
**Dependencies:**  
- Regência Data Pipeline (for preposition patterns)
- Deterministic Blank Replacement (for reliable generation)
- Sentence Quality Analysis (optional, for current stats)

**Estimated Time:** 8-10 hours

## Problem Statement

Current sentence generation is generic and monotonous because prompts lack linguistic guidance:

1. **Trigger word monotony** - "quando" appears in 50%+ of Futuro do Subjuntivo sentences
2. **Verb placement sameness** - 70%+ of complex tense verbs in positions 1-3
3. **Missing variety** - No guidance on cultural themes or colloquial connectors
4. **No preposition enforcement** - Can't guarantee regência demonstrations
5. **No distribution control** - Can't maintain balanced trigger word usage

**Current prompt example:**
```
Generate sentence using "fizer" in Futuro do Subjuntivo.
CEFR: A2
Output only the sentence.
```

**What we need:**
```
Generate sentence using "fizer" in Futuro do Subjuntivo.

TRIGGER REQUIREMENT:
- Use "assim que" (temporal context)
- Currently under-represented (8% vs target 15%)

REGÊNCIA REQUIREMENT:
- Verb "fazer" takes DIRECT OBJECT (no preposition)
- Pattern: fizer [direct object]

SENTENCE STRUCTURE:
- Create complex sentence with dependent clause
- Place verb in MIDDLE of dependent clause (not immediately after trigger)

CULTURAL CONTEXT:
- Theme: trabalho (work-related scenario)
- Consider connector: "aí" or "então"

CEFR: A2
```

## Goals

Build a corpus system that:
1. **Guides** LLM generation with specific linguistic constraints
2. **Balances** trigger word distribution across subjunctive tenses
3. **Enforces** verb placement ratios (early vs late)
4. **Demonstrates** regência patterns systematically
5. **Injects** Brazilian cultural context and colloquial language

## Solution Architecture

### Three-Component System

```
┌──────────────────────┐
│ Corpus Data          │ → sentence-generation-corpus.json
│ (manually curated)   │   (triggers, weights, quotas, themes)
└──────────┬───────────┘
           │
           ▼
┌──────────────────────┐
│ Guidance Builder     │ → Selects trigger, builds constraints
│ (smart selection)    │   (based on current stats)
└──────────┬───────────┘
           │
           ▼
┌──────────────────────┐
│ Prompt Builder       │ → Injects guidance into LLM prompt
│ (enriched prompts)   │   (structured, explicit requirements)
└──────────────────────┘
```

## Data Structures

### Corpus Configuration

```typescript
interface SentenceGenerationCorpus {
  version: string;
  lastUpdated: string;
  
  globalRegencia: {
    [lemma: string]: {
      prepositions: string[];  // ["de"], ["a", "—"], etc.
    };
  };
  
  tenses: {
    [tenseId: string]: {
      triggers?: TriggerPhraseGroup;
      verbPlacement?: {
        early: number;    // 0.0-1.0 (target % with verb in positions 1-3)
        late: number;     // 0.0-1.0 (target % with verb in positions 4+)
      };
      culturalGuidance?: {
        [cefrLevel: string]: {
          themes?: string[];              // ["trabalho", "família", "burocracia"]
          colloquialConnectors?: string[]; // ["aí", "então", "viu?"]
        };
      };
    };
  };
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

interface TriggerPhrase {
  phrase: string;       // "quando", "se", "assim que"
  weight: number;       // Selection probability (0.0-1.0) based on real frequency
  maxQuota: number;     // Maximum percentage allowed (0.0-1.0) for pedagogical variety
}
```

### Example Corpus Entry

```json
{
  "version": "1.0",
  "lastUpdated": "2025-12-31T14:00:00Z",
  "globalRegencia": {
    "gostar": {"prepositions": ["de"]},
    "assistir": {"prepositions": ["a", "—"]},
    "fazer": {"prepositions": ["—"]}
  },
  "tenses": {
    "futuro-do-subjuntivo": {
      "triggers": {
        "temporal": [
          {"phrase": "quando", "weight": 0.30, "maxQuota": 0.25},
          {"phrase": "assim que", "weight": 0.15, "maxQuota": 0.15},
          {"phrase": "logo que", "weight": 0.08, "maxQuota": 0.12},
          {"phrase": "depois que", "weight": 0.10, "maxQuota": 0.12},
          {"phrase": "enquanto", "weight": 0.08, "maxQuota": 0.10}
        ],
        "conditional": [
          {"phrase": "se", "weight": 0.35, "maxQuota": 0.30},
          {"phrase": "mesmo se", "weight": 0.05, "maxQuota": 0.10}
        ],
        "relative_indefinite": [
          {"phrase": "quem", "weight": 0.08, "maxQuota": 0.15},
          {"phrase": "onde", "weight": 0.05, "maxQuota": 0.10}
        ]
      },
      "verbPlacement": {"early": 0.30, "late": 0.70},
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
          "themes": ["política", "economia", "meio ambiente", "trânsito"],
          "colloquialConnectors": ["aí", "então", "viu?", "né", "pô"]
        }
      }
    },
    "presente-do-subjuntivo": {
      "triggers": {
        "purpose": [
          {"phrase": "para que", "weight": 0.18, "maxQuota": 0.20},
          {"phrase": "a fim de que", "weight": 0.05, "maxQuota": 0.08}
        ],
        "conditional": [
          {"phrase": "caso", "weight": 0.15, "maxQuota": 0.18},
          {"phrase": "contanto que", "weight": 0.05, "maxQuota": 0.08}
        ],
        "concessive": [
          {"phrase": "embora", "weight": 0.12, "maxQuota": 0.15},
          {"phrase": "mesmo que", "weight": 0.08, "maxQuota": 0.12}
        ],
        "wishes_probability": [
          {"phrase": "talvez", "weight": 0.10, "maxQuota": 0.15},
          {"phrase": "tomara que", "weight": 0.10, "maxQuota": 0.15}
        ]
      },
      "verbPlacement": {"early": 0.60, "late": 0.40}
    }
  }
}
```

## Implementation Details

### Corpus Loader

```typescript
/**
 * Load and validate corpus configuration
 */
export function loadCorpusConfig(): SentenceGenerationCorpus {
  const corpusPath = 'Data/source/sentence-generation-corpus.json';
  
  if (!existsSync(corpusPath)) {
    throw new Error(`Corpus file not found: ${corpusPath}`);
  }
  
  const corpus: SentenceGenerationCorpus = loadJSON(corpusPath);
  
  // Validate structure
  validateCorpus(corpus);
  
  return corpus;
}

/**
 * Validate corpus configuration
 */
function validateCorpus(corpus: SentenceGenerationCorpus): void {
  // Check weights sum to reasonable values
  for (const [tenseId, config] of Object.entries(corpus.tenses)) {
    if (!config.triggers) continue;
    
    for (const [category, triggers] of Object.entries(config.triggers)) {
      const totalWeight = triggers.reduce((sum, t) => sum + t.weight, 0);
      
      if (totalWeight < 0.8 || totalWeight > 1.2) {
        console.warn(
          `⚠ ${tenseId}.${category}: weights sum to ${totalWeight} (expected ~1.0)`
        );
      }
      
      // Check quotas are valid
      for (const trigger of triggers) {
        if (trigger.maxQuota < 0 || trigger.maxQuota > 1) {
          throw new Error(
            `Invalid maxQuota for ${trigger.phrase}: ${trigger.maxQuota}`
          );
        }
      }
    }
    
    // Check verb placement ratios sum to 1.0
    if (config.verbPlacement) {
      const sum = config.verbPlacement.early + config.verbPlacement.late;
      if (Math.abs(sum - 1.0) > 0.01) {
        throw new Error(
          `${tenseId}: verbPlacement ratios must sum to 1.0 (got ${sum})`
        );
      }
    }
  }
}
```

### Trigger Selection Algorithm

```typescript
interface UsageStats {
  getCategoryUsage(category: string): number;
  getTriggerUsage(trigger: string): number;
  getVerbPlacementStats(tenseId: string): { early: number; late: number };
}

/**
 * Select trigger using category-first approach
 */
function selectTrigger(
  tenseConfig: TenseConfig,
  stats: UsageStats
): { trigger: TriggerPhrase; category: string } {
  
  const CATEGORY_QUOTA = 0.40;  // No category should exceed 40%
  
  // Step 1: Filter available categories
  const availableCategories = Object.entries(tenseConfig.triggers || {})
    .filter(([category, _]) => stats.getCategoryUsage(category) < CATEGORY_QUOTA)
    .map(([category, _]) => category);
  
  if (availableCategories.length === 0) {
    // All categories at quota, pick least-used
    availableCategories.push(
      Object.entries(tenseConfig.triggers || {})
        .map(([cat, _]) => ({ cat, usage: stats.getCategoryUsage(cat) }))
        .sort((a, b) => a.usage - b.usage)[0].cat
    );
  }
  
  // Step 2: Randomly select category
  const selectedCategory = randomChoice(availableCategories);
  const categoryTriggers = tenseConfig.triggers![selectedCategory];
  
  // Step 3: Filter triggers within category (respect maxQuota)
  let availableTriggers = categoryTriggers.filter(
    t => stats.getTriggerUsage(t.phrase) < t.maxQuota
  );
  
  // Fallback: if all triggers exceed quota, pick least-used
  if (availableTriggers.length === 0) {
    availableTriggers = categoryTriggers
      .map(t => ({ ...t, currentUsage: stats.getTriggerUsage(t.phrase) }))
      .sort((a, b) => a.currentUsage - b.currentUsage)
      .slice(0, 2);  // Take top 2 least-used
  }
  
  // Step 4: Weighted random selection
  const selectedTrigger = weightedRandom(availableTriggers, t => t.weight);
  
  return { trigger: selectedTrigger, category: selectedCategory };
}

/**
 * Weighted random selection
 */
function weightedRandom<T>(items: T[], weightFn: (item: T) => number): T {
  const totalWeight = items.reduce((sum, item) => sum + weightFn(item), 0);
  let random = Math.random() * totalWeight;
  
  for (const item of items) {
    random -= weightFn(item);
    if (random <= 0) {
      return item;
    }
  }
  
  return items[items.length - 1];  // Fallback
}

function randomChoice<T>(items: T[]): T {
  return items[Math.floor(Math.random() * items.length)];
}
```

### Regência Selection

```typescript
/**
 * Select preposition pattern for verb (rotates through all patterns)
 */
function selectRegenciaPattern(
  lemma: string,
  corpus: SentenceGenerationCorpus,
  existingSentenceCount: number
): string | null {
  
  const regencia = corpus.globalRegencia[lemma];
  if (!regencia || regencia.prepositions.length === 0) {
    return null;
  }
  
  // Rotate through all preposition patterns
  const selectedPrep = regencia.prepositions[
    existingSentenceCount % regencia.prepositions.length
  ];
  
  return selectedPrep;
}
```

### Guidance Builder

```typescript
/**
 * Build corpus-specific guidance for prompt
 */
function buildCorpusGuidance(
  form: FormData,
  tenseConfig: TenseConfig,
  stats: UsageStats
): string {
  
  const sections: string[] = [];
  
  // 1. Trigger word requirement
  if (tenseConfig.triggers) {
    const { trigger, category } = selectTrigger(tenseConfig, stats);
    const semanticContext = getSemanticContext(category);
    
    // Special handling for mid-position triggers
    const positionNote = ['sem que', 'para que', 'a fim de que'].includes(trigger.phrase)
      ? `\n- NOTE: "${trigger.phrase}" typically appears MID-SENTENCE, not at the start\n- Example: [main clause], ${trigger.phrase} [dependent clause]`
      : '';
    
    sections.push(`
TRIGGER REQUIREMENT:
- Trigger word: "${trigger.phrase}"
- Semantic context: ${category} (${semanticContext})
- The verb form [${form.form}] must appear in the dependent clause introduced by "${trigger.phrase}"${positionNote}`);
  }
  
  // 2. Regência requirement
  const corpus = loadCorpusConfig();
  const existingSentences = stats.getSentencesForLemma(form.lemma, form.tenseId);
  const selectedPrep = selectRegenciaPattern(form.lemma, corpus, existingSentences.length);
  
  if (selectedPrep) {
    if (selectedPrep !== '—') {
      sections.push(`
REGÊNCIA REQUIREMENT:
- Verb "${form.lemma}" (as [${form.form}]) MUST be followed by: ${selectedPrep}
- Pattern: ${form.form} ${selectedPrep} [object]
- Example: "...${form.form} ${selectedPrep} casa"`);
    } else {
      sections.push(`
REGÊNCIA REQUIREMENT:
- Verb "${form.lemma}" (as [${form.form}]) takes a DIRECT OBJECT (no preposition)
- Pattern: ${form.form} [direct object]
- Example: "...${form.form} alguém"`);
    }
  }
  
  // 3. Sentence structure (verb placement)
  const placementStats = stats.getVerbPlacementStats(form.tenseId);
  const shouldUseLate = shouldTargetLatePlacement(
    tenseConfig.verbPlacement,
    placementStats
  );
  
  if (shouldUseLate) {
    sections.push(`
SENTENCE STRUCTURE:
- Create a complex sentence with a dependent clause
- Place the verb [${form.form}] in the MIDDLE of the dependent clause (not immediately after trigger)
- The main clause can come before or after the dependent clause`);
  } else {
    sections.push(`
SENTENCE STRUCTURE:
- The dependent clause should come early in the sentence
- The verb [${form.form}] should appear within the first 3-4 words of its clause`);
  }
  
  // 4. Cultural context
  const cultural = tenseConfig.culturalGuidance?.[form.cefrLevel];
  if (cultural?.themes) {
    const theme = randomChoice(cultural.themes);
    const connector = cultural.colloquialConnectors ? 
      randomChoice(cultural.colloquialConnectors) : null;
    
    sections.push(`
CULTURAL CONTEXT:
- Create sentence about: ${theme}
- Use authentic Brazilian Portuguese vocabulary${connector ? `\n- Consider using the connector "${connector}" if it fits naturally` : ''}`);
  }
  
  return sections.join('\n');
}

/**
 * Get semantic context explanation for category
 */
function getSemanticContext(category: string): string {
  const contexts: Record<string, string> = {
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
  return contexts[category] || 'General usage';
}

/**
 * Determine if we should target late verb placement
 */
function shouldTargetLatePlacement(
  targetPlacement?: { early: number; late: number },
  currentStats?: { early: number; late: number }
): boolean {
  
  if (!targetPlacement) return false;
  
  // If no current stats, use probability based on target
  if (!currentStats) {
    return Math.random() < targetPlacement.late;
  }
  
  // If current late% is below target by 10%+, prefer late
  const currentLate = currentStats.late / (currentStats.early + currentStats.late);
  return currentLate < (targetPlacement.late - 0.10);
}
```

### Updated Prompt Builder

```typescript
/**
 * Build LLM prompt with corpus guidance
 */
export function buildLocalPrompt(
  representativeForms: FormWithLemma[],
  formsForPrompt: FormData[],
  corpusConfig?: TenseConfig,
  currentStats?: UsageStats
): { prompt: string; systemPrompt: string } {
  
  const targetForm = formsForPrompt[0].form;
  const lemma = formsForPrompt[0].lemma;
  
  // Build corpus-specific guidance
  let corpusGuidance = '';
  if (corpusConfig && currentStats) {
    corpusGuidance = buildCorpusGuidance(
      formsForPrompt[0],
      corpusConfig,
      currentStats
    );
  }
  
  const prompt = `Generate exactly ONE natural Brazilian Portuguese sentence using the verb form [${targetForm}] from the lemma "${lemma}".

${corpusGuidance}

CRITICAL INSTRUCTIONS:
- The verb form [${targetForm}] MUST appear exactly once in the sentence
- Generate a COMPLETE sentence with the verb spelled out (do NOT use blanks or underscores)
- The sentence should be grammatically correct and natural
- Minimum 7 words total

CEFR Level Guidance:
${buildCefrGuidance(formsForPrompt[0].cefrLevel)}

Output ONLY the sentence, nothing else.`;
  
  const systemPrompt = `You are a Brazilian Portuguese language expert creating example sentences for language learners.
Focus on natural, conversational Brazilian Portuguese.
Always include the specified verb form exactly as given.
Follow all structural and linguistic requirements precisely.`;
  
  return { prompt, systemPrompt };
}
```

## Corpus Population Strategy

### Bootstrap Script

```typescript
/**
 * Bootstrap corpus from existing sentences + manual defaults
 */
async function bootstrapCorpus(): Promise<void> {
  console.log('Analyzing existing sentences...');
  const existing = await analyzeExistingSentences();
  
  console.log('Loading fallback defaults...');
  const defaults = loadFallbackDefaults();
  
  const corpus: SentenceGenerationCorpus = {
    version: '1.0-bootstrap',
    lastUpdated: new Date().toISOString(),
    globalRegencia: {},  // Populated separately
    tenses: {}
  };
  
  // Merge existing data with fallback defaults
  for (const [tenseId, fallback] of Object.entries(defaults)) {
    corpus.tenses[tenseId] = existing[tenseId] || fallback;
  }
  
  const outputPath = 'Data/intermediate/sentence-generation-corpus-bootstrap.json';
  await writeJSON(outputPath, corpus);
  
  console.log(`✓ Wrote ${outputPath}`);
  console.log('');
  console.log('Next steps:');
  console.log('1. Review bootstrap corpus');
  console.log('2. Manually curate trigger weights and quotas');
  console.log('3. Add cultural themes for A1-B2');
  console.log('4. Copy to Data/source/sentence-generation-corpus.json');
}

/**
 * Fallback defaults for tenses with no existing data
 */
function loadFallbackDefaults(): Record<string, TenseConfig> {
  return {
    'futuro-do-subjuntivo': {
      triggers: {
        temporal: [
          {phrase: 'quando', weight: 0.30, maxQuota: 0.25}
        ],
        conditional: [
          {phrase: 'se', weight: 0.35, maxQuota: 0.30}
        ]
      },
      verbPlacement: {early: 0.40, late: 0.60}
    },
    'presente-do-subjuntivo': {
      triggers: {
        conditional: [
          {phrase: 'caso', weight: 0.20, maxQuota: 0.25}
        ],
        wishes_probability: [
          {phrase: 'talvez', weight: 0.15, maxQuota: 0.20}
        ]
      },
      verbPlacement: {early: 0.60, late: 0.40}
    },
    'preterito-imperfeito-do-subjuntivo': {
      triggers: {
        conditional_counterfactual: [
          {phrase: 'se', weight: 0.40, maxQuota: 0.35}
        ]
      },
      verbPlacement: {early: 0.50, late: 0.50}
    }
  };
}
```

## Implementation Plan

### Phase 1: Data Structure & Loader (2 hours)

**Tasks:**
- Define TypeScript interfaces
- Create `lib/corpus-loader.ts`
- Implement validation
- Write unit tests

**Deliverable:** Corpus loader with validation

### Phase 2: Bootstrap Corpus (2 hours)

**Tasks:**
- Create `bootstrap-corpus.ts`
- Analyze existing sentences (if available)
- Define fallback defaults
- Generate bootstrap corpus

**Deliverable:** `sentence-generation-corpus-bootstrap.json`

### Phase 3: Manual Curation (2-3 hours)

**Tasks:**
- Review bootstrap corpus
- Adjust trigger weights based on real frequency
- Set pedagogical quotas
- Add cultural themes for A1-B2
- Copy regência from production file

**Deliverable:** `Data/source/sentence-generation-corpus.json`

### Phase 4: Selection Algorithms (2-3 hours)

**Tasks:**
- Implement trigger selection (category-first)
- Implement regência rotation
- Implement placement decision logic
- Write unit tests

**Deliverable:** Working selection algorithms

### Phase 5: Guidance Builder (2 hours)

**Tasks:**
- Create `lib/corpus-guidance-builder.ts`
- Implement prompt section builders
- Update `buildLocalPrompt()`
- Test with sample data

**Deliverable:** Enriched prompt generation

### Phase 6: Integration Testing (1 hour)

**Tasks:**
- Test full flow with corpus
- Verify trigger distribution
- Check regência enforcement
- Validate verb placement

**Deliverable:** End-to-end validation

## Success Metrics

**Trigger Distribution (after 100 sentences):**
- No trigger exceeds maxQuota by > 5%
- All expected triggers appear at least once
- Category usage balanced (no category > 40%)

**Verb Placement:**
- Early/late ratio within 10% of target
- Complex tenses show > 50% late placement

**Regência Coverage:**
- All preposition patterns demonstrated
- Rotation works (each prep appears before repeating)

**Cultural Context:**
- 30%+ of sentences include cultural themes
- Colloquial connectors appear naturally

## Future Enhancements

1. **Dynamic weight adjustment** - Learn optimal weights from accepted sentences
2. **Multi-trigger sentences** - Handle sentences with multiple triggers
3. **Theme clustering** - Group related sentences by topic
4. **Difficulty progression** - Gradually increase complexity within CEFR level
5. **Cross-reference checking** - Ensure variety across lemmas within same tense

## Notes

**Why separate corpus from code?**
- Easier to curate and review
- Non-programmers can contribute
- Version controlled for transparency
- Can experiment with different configurations

**Why category-first selection?**
- Prevents semantic monotony (not just trigger monotony)
- Forces variety in how triggers are used
- Better pedagogical coverage

**Why bootstrap + manual curation?**
- Learn from existing data where available
- Provide sensible defaults for new tenses
- Allow human expertise to guide weights
- Iterative refinement based on results
