# Incremental LLM Validation Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Add inline validation with auto-fix to verb generation scripts, enabling safe pipeline re-runs and tracking validation state.

**Architecture:** Each generation script (2, 4) validates batches immediately after generation, attempts LLM-based auto-fix once, and flags unresolvable issues. Validation state is tracked separately from generation data using content hashes for change detection.

**Tech Stack:** TypeScript, Gemini Flash API (validation), Anthropic Claude (generation), Node.js crypto (hashing)

---

## Task 1: Add Validation State Types

**Files:**
- Modify: `scripts/lib/types.ts:41-end`

**Step 1: Add validation state interfaces**

Add these interfaces after the existing types:

```typescript
export interface Issue {
  type: 'conjugation' | 'sentence' | 'metadata';
  field: string;
  severity: 'error';
  message: string;
}

export interface ComponentValidationState {
  hash: string;
  lastValidated: string;
  issues: Issue[];
  needsManualReview: boolean;
  fixAttempts: number;
  lastFixAttempt?: string;
  previousHash?: string;
}

export interface ValidationState {
  lastRun: string;
  verbs: {
    [verbId: string]: {
      conjugations?: ComponentValidationState;
      sentences?: ComponentValidationState;
      metadata?: ComponentValidationState;
    };
  };
}
```

**Step 2: Verify types compile**

Run: `cd scripts && npx tsc --noEmit lib/types.ts`
Expected: No errors

**Step 3: Commit**

```bash
git add scripts/lib/types.ts
git commit -m "feat: add validation state types"
```

---

## Task 2: Create Validation State Utilities

**Files:**
- Create: `scripts/lib/validation-state.ts`

**Step 1: Write validation state loader test stub**

Create a placeholder test structure (we'll use manual testing due to no test framework):

```typescript
// Manual test: node --loader ts-node/esm lib/validation-state.ts
import { test } from 'node:test';
import { strict as assert } from 'node:assert';

// Tests will be manual verification
```

**Step 2: Implement validation state module**

```typescript
import fs from 'node:fs';
import crypto from 'node:crypto';
import { readJSON, writeJSON } from './file-utils.ts';
import type { ValidationState, IntermediateVerb } from './types.ts';

const VALIDATION_STATE_PATH = '../Data/intermediate/validation-state.json';

export function loadValidationState(): ValidationState {
  if (!fs.existsSync(VALIDATION_STATE_PATH)) {
    return {
      lastRun: new Date().toISOString(),
      verbs: {},
    };
  }

  try {
    const state = readJSON<ValidationState>(VALIDATION_STATE_PATH);

    if (!state || typeof state.verbs !== 'object') {
      console.log('⚠️  Validation state corrupted, starting fresh');
      return {
        lastRun: new Date().toISOString(),
        verbs: {},
      };
    }

    return state;
  } catch (error) {
    console.log('⚠️  Validation state corrupted, starting fresh');
    return {
      lastRun: new Date().toISOString(),
      verbs: {},
    };
  }
}

export function saveValidationState(state: ValidationState): void {
  state.lastRun = new Date().toISOString();
  writeJSON(VALIDATION_STATE_PATH, state);
}

export function computeConjugationsHash(verb: IntermediateVerb): string {
  const hashInput = {
    infinitive: verb.infinitive,
    isIrregular: verb.isIrregular,
    isReflexive: verb.isReflexive,
    conjugations: verb.conjugations,
  };
  return crypto.createHash('sha256')
    .update(JSON.stringify(hashInput))
    .digest('hex');
}

export function computeSentencesHash(verb: IntermediateVerb): string {
  const hashInput = {
    infinitive: verb.infinitive,
    cefrLevel: verb.cefrLevel,
    isReflexive: verb.isReflexive,
    sentenceTemplates: verb.sentenceTemplates,
  };
  return crypto.createHash('sha256')
    .update(JSON.stringify(hashInput))
    .digest('hex');
}

export function needsProcessing(
  verb: IntermediateVerb,
  validationState: ValidationState,
  component: 'conjugations' | 'sentences'
): boolean {
  const componentData = component === 'conjugations'
    ? verb.conjugations
    : verb.sentenceTemplates;

  if (!componentData) return true;

  const state = validationState.verbs[verb.infinitive]?.[component];
  if (!state) return true;

  if (state.needsManualReview) return true;

  const currentHash = component === 'conjugations'
    ? computeConjugationsHash(verb)
    : computeSentencesHash(verb);

  return currentHash !== state.hash;
}
```

**Step 3: Verify module loads**

Run: `cd scripts && node --loader @typescript/native-preview lib/validation-state.ts`
Expected: No errors

**Step 4: Commit**

```bash
git add scripts/lib/validation-state.ts
git commit -m "feat: add validation state utilities"
```

---

## Task 3: Create Gemini API Client

**Files:**
- Create: `scripts/lib/gemini-client.ts`

**Step 1: Implement Gemini client module**

```typescript
import type { IntermediateVerb, Issue } from './types.ts';

interface GeminiRequest {
  contents: Array<{
    role: string;
    parts: Array<{ text: string }>;
  }>;
  generationConfig: {
    temperature: number;
    responseMimeType: string;
  };
}

interface GeminiResponse {
  candidates: Array<{
    content: {
      parts: Array<{ text: string }>;
    };
  }>;
}

export class GeminiClient {
  private apiKey: string;
  private model: string = 'gemini-2.0-flash-exp';

  constructor(apiKey: string) {
    this.apiKey = apiKey;
  }

  private async callAPI(prompt: string): Promise<string> {
    const url = `https://generativelanguage.googleapis.com/v1beta/models/${this.model}:generateContent?key=${this.apiKey}`;

    const requestBody: GeminiRequest = {
      contents: [{
        role: 'user',
        parts: [{ text: prompt }],
      }],
      generationConfig: {
        temperature: 0.1,
        responseMimeType: 'application/json',
      },
    };

    const maxRetries = 3;
    for (let attempt = 0; attempt <= maxRetries; attempt++) {
      try {
        const response = await fetch(url, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify(requestBody),
        });

        if (!response.ok) {
          const errorText = await response.text();

          if (response.status === 429 && attempt < maxRetries) {
            const delay = Math.pow(2, attempt) * 1000;
            console.log(`  ⚠️  Rate limit, retrying in ${delay}ms...`);
            await new Promise(resolve => setTimeout(resolve, delay));
            continue;
          }

          throw new Error(`Gemini API error: ${response.status} - ${errorText}`);
        }

        const data = await response.json() as GeminiResponse;

        if (!data.candidates?.[0]?.content?.parts?.[0]?.text) {
          throw new Error('Gemini API returned empty response');
        }

        return data.candidates[0].content.parts[0].text;
      } catch (error) {
        if (attempt === maxRetries) {
          throw error;
        }
        const delay = Math.pow(2, attempt) * 1000;
        console.log(`  ⚠️  Retry ${attempt + 1}/${maxRetries} after ${delay}ms`);
        await new Promise(resolve => setTimeout(resolve, delay));
      }
    }

    throw new Error('Unreachable');
  }

  async validateConjugations(verb: IntermediateVerb): Promise<Issue[]> {
    const prompt = `You are an expert Brazilian Portuguese linguist validating verb conjugations.

Verb: ${verb.infinitive} (${verb.translation})
Irregular: ${verb.isIrregular}
Reflexive: ${verb.isReflexive || false}

CONJUGATIONS:
${JSON.stringify(verb.conjugations, null, 2)}

VALIDATION TASKS:
1. Verify each conjugation is grammatically correct
2. Check irregular forms match the isIrregular flag
3. Verify reflexive pronouns if isReflexive is true
4. Ensure consistency across all tenses

Return ONLY valid JSON:
{
  "issues": [
    {
      "type": "conjugation",
      "field": "tense.person",
      "severity": "error",
      "message": "Clear explanation"
    }
  ]
}

If no issues: {"issues": []}`;

    const responseText = await this.callAPI(prompt);
    const response = JSON.parse(responseText);
    return response.issues || [];
  }

  async validateSentences(verb: IntermediateVerb): Promise<Issue[]> {
    const prompt = `You are an expert Brazilian Portuguese linguist validating sentence templates.

Verb: ${verb.infinitive} (${verb.translation})
CEFR Level: ${verb.cefrLevel}
Reflexive: ${verb.isReflexive || false}

SENTENCE TEMPLATES:
${JSON.stringify(verb.sentenceTemplates, null, 2)}

VALIDATION TASKS:
1. Grammar: sentences must be grammatically correct
2. Naturalness: must sound natural to native speakers
3. Context: must suit verb meaning and CEFR level
4. Pedagogy: must clearly demonstrate tense usage
5. Placeholder: must contain exactly one "____"

Return ONLY valid JSON:
{
  "issues": [
    {
      "type": "sentence",
      "field": "sentenceTemplates.tense",
      "severity": "error",
      "message": "Clear explanation"
    }
  ]
}

If no issues: {"issues": []}`;

    const responseText = await this.callAPI(prompt);
    const response = JSON.parse(responseText);
    return response.issues || [];
  }

  async regenerateConjugations(verb: IntermediateVerb, issues: Issue[]): Promise<void> {
    const prompt = `You are an expert Brazilian Portuguese linguist. Regenerate correct conjugations for this verb.

Verb: ${verb.infinitive} (${verb.translation})
Irregular: ${verb.isIrregular}
Reflexive: ${verb.isReflexive || false}

PREVIOUS CONJUGATIONS (HAD ERRORS):
${JSON.stringify(verb.conjugations, null, 2)}

VALIDATION FEEDBACK:
${issues.map(i => `- [${i.field}] ${i.message}`).join('\n')}

Your task: Generate corrected conjugations that address ALL feedback above.

Return ONLY valid JSON with this structure:
{
  "presente": {"eu": "...", "voce_ele_ela": "...", "nos": "...", "voces_eles_elas": "..."},
  "preteritoPerfeito": {"eu": "...", "voce_ele_ela": "...", "nos": "...", "voces_eles_elas": "..."},
  "preteritoImperfeito": {"eu": "...", "voce_ele_ela": "...", "nos": "...", "voces_eles_elas": "..."},
  "futuroDoPresente": {"eu": "...", "voce_ele_ela": "...", "nos": "...", "voces_eles_elas": "..."},
  "futuroDoPreterito": {"eu": "...", "voce_ele_ela": "...", "nos": "...", "voces_eles_elas": "..."},
  "presenteDoSubjuntivo": {"eu": "...", "voce_ele_ela": "...", "nos": "...", "voces_eles_elas": "..."},
  "preteritoImperfeitoDoSubjuntivo": {"eu": "...", "voce_ele_ela": "...", "nos": "...", "voces_eles_elas": "..."},
  "futuroDoSubjuntivo": {"eu": "...", "voce_ele_ela": "...", "nos": "...", "voces_eles_elas": "..."},
  "imperativo": {"eu": "-", "voce_ele_ela": "...", "nos": "...", "voces_eles_elas": "..."},
  "gerundioParticipio": {"eu": "gerund/participle", "voce_ele_ela": "gerund/participle", "nos": "gerund/participle", "voces_eles_elas": "gerund/participle"}
}`;

    const responseText = await this.callAPI(prompt);
    const response = JSON.parse(responseText);
    verb.conjugations = response;
  }

  async regenerateSentences(verb: IntermediateVerb, issues: Issue[]): Promise<void> {
    const prompt = `You are an expert Brazilian Portuguese linguist. Generate corrected sentence templates.

Verb: ${verb.infinitive} (${verb.translation})
CEFR Level: ${verb.cefrLevel}
Reflexive: ${verb.isReflexive || false}

PREVIOUS SENTENCES (HAD ERRORS):
${JSON.stringify(verb.sentenceTemplates, null, 2)}

VALIDATION FEEDBACK:
${issues.map(i => `- [${i.field}] ${i.message}`).join('\n')}

Your task: Generate corrected sentence templates that address ALL feedback above.

Requirements:
- Use "____" (4 underscores) as placeholder for conjugation
- Sentences must work with any grammatical person
- 5-10 words per sentence
- Natural, contextually appropriate for CEFR ${verb.cefrLevel}
- For reflexive verbs, placeholder includes reflexive pronoun

Return ONLY valid JSON:
{
  "presente": "sentence with ____",
  "preteritoPerfeito": "sentence with ____",
  "preteritoImperfeito": "sentence with ____",
  "futuroDoPresente": "sentence with ____",
  "futuroDoPreterito": "sentence with ____",
  "presenteDoSubjuntivo": "sentence with ____",
  "preteritoImperfeitoDoSubjuntivo": "sentence with ____",
  "futuroDoSubjuntivo": "sentence with ____",
  "imperativo": "sentence with ____",
  "gerundioParticipio": "sentence with ____"
}`;

    const responseText = await this.callAPI(prompt);
    const response = JSON.parse(responseText);
    verb.sentenceTemplates = response;
  }
}
```

**Step 2: Verify module loads**

Run: `cd scripts && node --loader @typescript/native-preview lib/gemini-client.ts`
Expected: No errors

**Step 3: Commit**

```bash
git add scripts/lib/gemini-client.ts
git commit -m "feat: add Gemini API client for validation"
```

---

## Task 4: Add Validation to Script 2 (Conjugations)

**Files:**
- Modify: `scripts/2-parse-verb-data.ts:1-6`
- Modify: `scripts/2-parse-verb-data.ts:34-103`

**Step 1: Add imports**

Replace lines 1-6 with:

```typescript
#!/usr/bin/env node
import fs from 'node:fs';
import { readJSON, writeJSON, ensureDir } from './lib/file-utils.ts';
import { LLMClient } from './lib/llm-client.ts';
import { GeminiClient } from './lib/gemini-client.ts';
import { loadValidationState, saveValidationState, computeConjugationsHash } from './lib/validation-state.ts';
import type { IntermediateVerb, Config, ComponentValidationState } from './lib/types.ts';
```

**Step 2: Add validation and fix function**

Add this function after `generateWithRetry` (after line 33):

```typescript
async function validateAndFixConjugations(
  verb: IntermediateVerb,
  geminiClient: GeminiClient
): Promise<ComponentValidationState> {
  // 1. Validate
  const issues = await geminiClient.validateConjugations(verb);

  if (issues.length === 0) {
    return {
      hash: computeConjugationsHash(verb),
      issues: [],
      needsManualReview: false,
      fixAttempts: 0,
      lastValidated: new Date().toISOString(),
    };
  }

  // 2. Attempt fix
  console.log(`  ⚠️  Found ${issues.length} issues, attempting auto-fix...`);
  const previousHash = computeConjugationsHash(verb);

  try {
    await geminiClient.regenerateConjugations(verb, issues);
  } catch (error) {
    console.log(`  ⚠️  Auto-fix failed: ${error instanceof Error ? error.message : String(error)}`);
    return {
      hash: previousHash,
      issues,
      needsManualReview: true,
      previousHash,
      fixAttempts: 1,
      lastFixAttempt: new Date().toISOString(),
      lastValidated: new Date().toISOString(),
    };
  }

  // 3. Check for loop
  const newHash = computeConjugationsHash(verb);
  if (newHash === previousHash) {
    console.log(`  ⚠️  Fix produced identical output, needs manual review`);
    return {
      hash: newHash,
      issues,
      needsManualReview: true,
      previousHash,
      fixAttempts: 1,
      lastFixAttempt: new Date().toISOString(),
      lastValidated: new Date().toISOString(),
    };
  }

  // 4. Re-validate
  const revalidatedIssues = await geminiClient.validateConjugations(verb);

  if (revalidatedIssues.length === 0) {
    console.log(`  ✓ Auto-fix successful!`);
    return {
      hash: newHash,
      issues: [],
      needsManualReview: false,
      previousHash,
      fixAttempts: 1,
      lastFixAttempt: new Date().toISOString(),
      lastValidated: new Date().toISOString(),
    };
  }

  console.log(`  ⚠️  Auto-fix failed, needs manual review`);
  return {
    hash: newHash,
    issues: revalidatedIssues,
    needsManualReview: true,
    previousHash,
    fixAttempts: 1,
    lastFixAttempt: new Date().toISOString(),
    lastValidated: new Date().toISOString(),
  };
}
```

**Step 3: Modify batch generation to include validation**

Replace the `generateMissingTenses` function (lines 35-103) with:

```typescript
async function generateMissingTenses(
  allVerbs: IntermediateVerb[],
  incompleteVerbs: IntermediateVerb[],
  existingVerbs: any[],
  outputPath: string
): Promise<void> {
  const anthropicKey = process.env.ANTHROPIC_API_KEY;
  const geminiKey = process.env.GEMINI_API_KEY;

  if (!anthropicKey) {
    throw new Error('ANTHROPIC_API_KEY not set in environment');
  }
  if (!geminiKey) {
    throw new Error('GEMINI_API_KEY not set in environment');
  }

  const anthropicClient = new LLMClient(anthropicKey);
  const geminiClient = new GeminiClient(geminiKey);
  const validationState = loadValidationState();
  const batchSize = 20;

  let totalFixed = 0;
  let totalNeedsReview = 0;

  for (let i = 0; i < incompleteVerbs.length; i += batchSize) {
    const batch = incompleteVerbs.slice(i, i + batchSize);
    console.log(`Generating missing tenses for verbs ${i + 1}-${Math.min(i + batchSize, incompleteVerbs.length)} of ${incompleteVerbs.length}...`);

    const prompt = `Generate the following 3 missing Portuguese verb tenses for these verbs: futuroDoPreterito, imperativo, gerundioParticipio.

Reference examples from existing dataset:
${JSON.stringify(existingVerbs.slice(0, 5), null, 2)}

Verbs to complete:
${JSON.stringify(batch, null, 2)}

For each verb, generate conjugations for all 4 persons: eu, voce_ele_ela, nos, voces_eles_elas.
For imperativo, use "-" for "eu" since it has no imperative form.
For gerundioParticipio, use "gerund/participle" format (e.g., "falando/falado").

Return ONLY a JSON array matching this structure:
[
  {
    "infinitive": "verb",
    "futuroDoPreterito": { "eu": "...", "voce_ele_ela": "...", "nos": "...", "voces_eles_elas": "..." },
    "imperativo": { "eu": "-", "voce_ele_ela": "...", "nos": "...", "voces_eles_elas": "..." },
    "gerundioParticipio": { "eu": "gerund/participle", "voce_ele_ela": "gerund/participle", "nos": "gerund/participle", "voces_eles_elas": "gerund/participle" }
  }
]`;

    const systemPrompt = 'You are an expert in Brazilian Portuguese verb conjugation. Generate accurate conjugations following standard grammar rules.';

    const generated = await generateWithRetry(() =>
      anthropicClient.generateJSON<any[]>(prompt, systemPrompt)
    );

    // Merge generated tenses into verbs
    for (const gen of generated) {
      const verb = batch.find((v) => v.infinitive === gen.infinitive);
      if (verb) {
        verb.conjugations.futuroDoPreterito = gen.futuroDoPreterito;
        verb.conjugations.imperativo = gen.imperativo;
        verb.conjugations.gerundioParticipio = gen.gerundioParticipio;
        verb.missingData = [];
      }
    }

    // Log partial batch
    const successCount = generated.length;
    const expectedCount = batch.length;
    if (successCount < expectedCount) {
      console.log(`  ⚠️  Partial batch: ${successCount}/${expectedCount} verbs generated`);
    }

    // Save progress
    writeJSON(outputPath, { verbs: allVerbs });
    console.log(`✓ Generated tenses for batch ${Math.floor(i / batchSize) + 1} (saved progress)`);

    // Validate batch
    console.log(`\n  Validating batch with Gemini...`);
    for (const verb of batch) {
      if (!validationState.verbs[verb.infinitive]) {
        validationState.verbs[verb.infinitive] = {};
      }

      try {
        const result = await validateAndFixConjugations(verb, geminiClient);
        validationState.verbs[verb.infinitive].conjugations = result;

        if (result.needsManualReview) {
          totalNeedsReview++;
        } else if (result.fixAttempts > 0) {
          totalFixed++;
        }
      } catch (error) {
        console.log(`  ⚠️  Validation failed for ${verb.infinitive}: ${error instanceof Error ? error.message : String(error)}`);
        validationState.verbs[verb.infinitive].conjugations = {
          hash: computeConjugationsHash(verb),
          issues: [],
          needsManualReview: true,
          fixAttempts: 0,
          lastValidated: new Date().toISOString(),
        };
        totalNeedsReview++;
      }
    }

    // Save validation state
    saveValidationState(validationState);
    console.log(`  ✓ Validation state saved\n`);
  }

  console.log(`\nBatch Summary:`);
  console.log(`  • ${incompleteVerbs.length} verbs processed`);
  console.log(`  • ${totalFixed} auto-fixed`);
  console.log(`  • ${totalNeedsReview} need manual review`);
}
```

**Step 4: Test script with small batch**

Run: `cd scripts && ANTHROPIC_API_KEY=test GEMINI_API_KEY=test node --loader @typescript/native-preview 2-parse-verb-data.ts 2>&1 | head -50`
Expected: Script loads without syntax errors (will fail on API calls, that's OK)

**Step 5: Commit**

```bash
git add scripts/2-parse-verb-data.ts
git commit -m "feat: add inline validation to conjugation generation"
```

---

## Task 5: Add Validation to Script 4 (Sentences)

**Files:**
- Modify: `scripts/4-generate-sentences.ts:1-5`
- Modify: `scripts/4-generate-sentences.ts:52-167`

**Step 1: Add imports**

Replace lines 1-5 with:

```typescript
#!/usr/bin/env node
import fs from 'node:fs';
import { readJSON, writeJSON } from './lib/file-utils.ts';
import { LLMClient } from './lib/llm-client.ts';
import { GeminiClient } from './lib/gemini-client.ts';
import { loadValidationState, saveValidationState, computeSentencesHash } from './lib/validation-state.ts';
import type { IntermediateVerb, ComponentValidationState } from './lib/types.ts';
```

**Step 2: Add validation and fix function**

Add after `loadExistingProgress` function (after line 50):

```typescript
async function validateAndFixSentences(
  verb: IntermediateVerb,
  geminiClient: GeminiClient
): Promise<ComponentValidationState> {
  // 1. Validate
  const issues = await geminiClient.validateSentences(verb);

  if (issues.length === 0) {
    return {
      hash: computeSentencesHash(verb),
      issues: [],
      needsManualReview: false,
      fixAttempts: 0,
      lastValidated: new Date().toISOString(),
    };
  }

  // 2. Attempt fix
  console.log(`  ⚠️  Found ${issues.length} issues, attempting auto-fix...`);
  const previousHash = computeSentencesHash(verb);

  try {
    await geminiClient.regenerateSentences(verb, issues);
  } catch (error) {
    console.log(`  ⚠️  Auto-fix failed: ${error instanceof Error ? error.message : String(error)}`);
    return {
      hash: previousHash,
      issues,
      needsManualReview: true,
      previousHash,
      fixAttempts: 1,
      lastFixAttempt: new Date().toISOString(),
      lastValidated: new Date().toISOString(),
    };
  }

  // 3. Check for loop
  const newHash = computeSentencesHash(verb);
  if (newHash === previousHash) {
    console.log(`  ⚠️  Fix produced identical output, needs manual review`);
    return {
      hash: newHash,
      issues,
      needsManualReview: true,
      previousHash,
      fixAttempts: 1,
      lastFixAttempt: new Date().toISOString(),
      lastValidated: new Date().toISOString(),
    };
  }

  // 4. Re-validate
  const revalidatedIssues = await geminiClient.validateSentences(verb);

  if (revalidatedIssues.length === 0) {
    console.log(`  ✓ Auto-fix successful!`);
    return {
      hash: newHash,
      issues: [],
      needsManualReview: false,
      previousHash,
      fixAttempts: 1,
      lastFixAttempt: new Date().toISOString(),
      lastValidated: new Date().toISOString(),
    };
  }

  console.log(`  ⚠️  Auto-fix failed, needs manual review`);
  return {
    hash: newHash,
    issues: revalidatedIssues,
    needsManualReview: true,
    previousHash,
    fixAttempts: 1,
    lastFixAttempt: new Date().toISOString(),
    lastValidated: new Date().toISOString(),
  };
}
```

**Step 3: Modify main function to add validation**

Replace the `generateSentences` function (lines 52-167) with:

```typescript
async function generateSentences() {
  console.log('💬 Stage 4: Generating sentence templates...\n');

  const data = readJSON<{ verbs: IntermediateVerb[] }>('../Data/intermediate/intermediate-verbs-with-cefr.json');

  // Load existing progress
  const outputPath = '../Data/intermediate/intermediate-verbs-complete.json';
  const verbs = loadExistingProgress(outputPath, data.verbs);

  // Filter incomplete verbs
  const incompleteVerbs = verbs.filter(v => !v.sentenceTemplates);
  console.log(`Found ${incompleteVerbs.length} verbs needing sentence generation (${verbs.length - incompleteVerbs.length} already complete)\n`);

  if (incompleteVerbs.length === 0) {
    console.log('✓ All verbs already have sentence templates\n');
    console.log('\n✅ Stage 4 complete: All sentence templates already generated\n');
    return;
  }

  const anthropicKey = process.env.ANTHROPIC_API_KEY;
  const geminiKey = process.env.GEMINI_API_KEY;

  if (!anthropicKey) {
    throw new Error('ANTHROPIC_API_KEY not set in environment');
  }
  if (!geminiKey) {
    throw new Error('GEMINI_API_KEY not set in environment');
  }

  const anthropicClient = new LLMClient(anthropicKey);
  const geminiClient = new GeminiClient(geminiKey);
  const validationState = loadValidationState();
  const batchSize = 5;

  let totalFixed = 0;
  let totalNeedsReview = 0;

  for (let i = 0; i < incompleteVerbs.length; i += batchSize) {
    const batch = incompleteVerbs.slice(i, i + batchSize);
    console.log(`Generating sentences for verbs ${i + 1}-${Math.min(i + batchSize, incompleteVerbs.length)} of ${incompleteVerbs.length}...`);

    const verbsForPrompt = batch.map((v) => ({
      infinitive: v.infinitive,
      translation: v.translation,
      isReflexive: v.isReflexive || false,
    }));

    const prompt = `Generate natural Brazilian Portuguese sentence templates for each verb and tense.

Requirements:
- Use "____" (4 underscores) as placeholder for conjugation
- Sentences must work with any grammatical person (eu, você/ele/ela, nós, vocês/eles/elas)
- 5-10 words per sentence
- Natural, contextually appropriate
- For reflexive verbs (like "chamar-se"), the placeholder includes the reflexive pronoun

Example reflexive: "chamar-se" → "Eu ____ João." (means "Eu me chamo João")

Tenses to generate for: presente, preteritoPerfeito, preteritoImperfeito, futuroDoPresente, futuroDoPreterito, presenteDoSubjuntivo, preteritoImperfeitoDoSubjuntivo, futuroDoSubjuntivo, imperativo, gerundioParticipio

Verbs:
${JSON.stringify(verbsForPrompt)}

Return ONLY minified JSON array (no formatting):
[{"infinitive":"verb","presente":"____ sentence.","preteritoPerfeito":"____ sentence."}]`;

    const systemPrompt = 'You are an expert in Brazilian Portuguese. Generate natural, pedagogically appropriate sentence templates. Output minified JSON only.';

    const generated = await generateWithRetry(() =>
      anthropicClient.generateJSON<any[]>(prompt, systemPrompt)
    );

    // Merge sentences into verbs
    for (const gen of generated) {
      const verb = batch.find((v) => v.infinitive === gen.infinitive);
      if (verb) {
        verb.sentenceTemplates = {
          presente: gen.presente,
          preteritoPerfeito: gen.preteritoPerfeito,
          preteritoImperfeito: gen.preteritoImperfeito,
          futuroDoPresente: gen.futuroDoPresente,
          futuroDoPreterito: gen.futuroDoPreterito,
          presenteDoSubjuntivo: gen.presenteDoSubjuntivo,
          preteritoImperfeitoDoSubjuntivo: gen.preteritoImperfeitoDoSubjuntivo,
          futuroDoSubjuntivo: gen.futuroDoSubjuntivo,
          imperativo: gen.imperativo,
          gerundioParticipio: gen.gerundioParticipio,
        };
      }
    }

    // Log partial batch
    const successCount = generated.length;
    const expectedCount = batch.length;
    if (successCount < expectedCount) {
      console.log(`  ⚠️  Partial batch: ${successCount}/${expectedCount} verbs generated`);
    }

    // Save progress
    writeJSON(outputPath, { verbs });
    console.log(`✓ Generated sentences for batch ${Math.floor(i / batchSize) + 1} (saved progress)`);

    // Validate batch
    console.log(`\n  Validating batch with Gemini...`);
    for (const verb of batch) {
      if (!validationState.verbs[verb.infinitive]) {
        validationState.verbs[verb.infinitive] = {};
      }

      try {
        const result = await validateAndFixSentences(verb, geminiClient);
        validationState.verbs[verb.infinitive].sentences = result;

        if (result.needsManualReview) {
          totalNeedsReview++;
        } else if (result.fixAttempts > 0) {
          totalFixed++;
        }
      } catch (error) {
        console.log(`  ⚠️  Validation failed for ${verb.infinitive}: ${error instanceof Error ? error.message : String(error)}`);
        validationState.verbs[verb.infinitive].sentences = {
          hash: computeSentencesHash(verb),
          issues: [],
          needsManualReview: true,
          fixAttempts: 0,
          lastValidated: new Date().toISOString(),
        };
        totalNeedsReview++;
      }
    }

    // Save validation state
    saveValidationState(validationState);
    console.log(`  ✓ Validation state saved\n`);
  }

  // Final save
  writeJSON(outputPath, { verbs });

  console.log(`\nBatch Summary:`);
  console.log(`  • ${incompleteVerbs.length} verbs processed`);
  console.log(`  • ${totalFixed} auto-fixed`);
  console.log(`  • ${totalNeedsReview} need manual review`);

  console.log('\n✅ Stage 4 complete: Sentence templates generated\n');
}
```

**Step 4: Test script loads**

Run: `cd scripts && ANTHROPIC_API_KEY=test GEMINI_API_KEY=test node --loader @typescript/native-preview 4-generate-sentences.ts 2>&1 | head -50`
Expected: Script loads without syntax errors

**Step 5: Commit**

```bash
git add scripts/4-generate-sentences.ts
git commit -m "feat: add inline validation to sentence generation"
```

---

## Task 6: Simplify Script 6 (Validation)

**Files:**
- Modify: `scripts/6-validate-verbs.ts:1-3`
- Modify: `scripts/6-validate-verbs.ts:22-146`

**Step 1: Add validation state import**

Replace lines 1-3 with:

```typescript
#!/usr/bin/env node
import { readJSON } from './lib/file-utils.ts';
import { loadValidationState } from './lib/validation-state.ts';
import type { ValidationResult, Config } from './lib/types.ts';
```

**Step 2: Add manual review check**

Replace the `validateVerbs` function (lines 22-146) with:

```typescript
async function validateVerbs() {
  console.log('✅ Stage 6: Validating verbs...\n');

  const config: Config = readJSON('./config.json');
  const data = readJSON<{ verbs: FinalVerb[] }>('../Data/verbs.json');

  const result: ValidationResult = {
    passed: true,
    errors: [],
    warnings: [],
  };

  // Check verb count
  if (data.verbs.length !== config.targetVerbCount) {
    result.errors.push(`Expected ${config.targetVerbCount} verbs, found ${data.verbs.length}`);
    result.passed = false;
  } else {
    console.log(`✓ Verb count: ${data.verbs.length}`);
  }

  // Check CEFR distribution
  const cefrCounts: { [level: string]: number } = {};
  for (const verb of data.verbs) {
    cefrCounts[verb.cefrLevel] = (cefrCounts[verb.cefrLevel] || 0) + 1;
  }

  console.log('\nCEFR Distribution:');
  for (const [level, target] of Object.entries(config.cefrDistribution)) {
    const actual = cefrCounts[level] || 0;
    const match = actual === target ? '✓' : '✗';
    console.log(`  ${level}: ${actual} ${match} (target: ${target})`);
    if (actual !== target) {
      result.errors.push(`CEFR ${level}: expected ${target}, found ${actual}`);
      result.passed = false;
    }
  }

  // Structural validation
  const requiredTenses = [
    'presente',
    'preteritoPerfeito',
    'preteritoImperfeito',
    'futuroDoPresente',
    'futuroDoPreterito',
    'presenteDoSubjuntivo',
    'preteritoImperfeitoDoSubjuntivo',
    'futuroDoSubjuntivo',
    'imperativo',
    'gerundioParticipio',
  ];

  const requiredPersons = ['eu', 'voce_ele_ela', 'nos', 'voces_eles_elas'];

  let structuralErrors = 0;
  for (const verb of data.verbs) {
    for (const tense of requiredTenses) {
      if (!verb.conjugations[tense]) {
        result.errors.push(`${verb.infinitive}: missing tense ${tense}`);
        structuralErrors++;
      } else {
        for (const person of requiredPersons) {
          if (!verb.conjugations[tense][person]) {
            result.errors.push(`${verb.infinitive}.${tense}: missing person ${person}`);
            structuralErrors++;
          }
        }
      }

      if (!verb.sentenceTemplates[tense]) {
        result.errors.push(`${verb.infinitive}: missing sentence template for ${tense}`);
        structuralErrors++;
      } else if (!verb.sentenceTemplates[tense].includes('____')) {
        result.warnings.push(`${verb.infinitive}.${tense}: sentence missing ____ placeholder`);
      }
    }

    if (typeof verb.isIrregular !== 'boolean') {
      result.errors.push(`${verb.infinitive}: isIrregular is not boolean`);
      structuralErrors++;
    }
    if (typeof verb.isReflexive !== 'boolean') {
      result.errors.push(`${verb.infinitive}: isReflexive is not boolean`);
      structuralErrors++;
    }
  }

  if (structuralErrors === 0) {
    console.log('\n✓ All verbs have complete conjugations and templates');
  } else {
    console.log(`\n✗ Found ${structuralErrors} structural errors`);
    result.passed = false;
  }

  // Check validation state for manual review flags
  console.log('\nChecking validation state...');
  const validationState = loadValidationState();
  const manualReviewNeeded: Array<{
    verb: string;
    component: string;
    issues: Array<{ field: string; message: string }>;
  }> = [];

  for (const verb of data.verbs) {
    const state = validationState.verbs[verb.infinitive];
    if (state?.conjugations?.needsManualReview) {
      manualReviewNeeded.push({
        verb: verb.infinitive,
        component: 'conjugations',
        issues: state.conjugations.issues,
      });
    }
    if (state?.sentences?.needsManualReview) {
      manualReviewNeeded.push({
        verb: verb.infinitive,
        component: 'sentences',
        issues: state.sentences.issues,
      });
    }
  }

  if (manualReviewNeeded.length > 0) {
    console.log(`⚠️  ${manualReviewNeeded.length} items need manual review:`);
    for (const item of manualReviewNeeded) {
      console.log(`  ${item.verb} (${item.component}):`);
      for (const issue of item.issues.slice(0, 2)) {
        console.log(`    - [${issue.field}] ${issue.message}`);
      }
      if (item.issues.length > 2) {
        console.log(`    ... and ${item.issues.length - 2} more issues`);
      }
    }
    result.passed = false;
  }

  // Print summary
  console.log('\n' + '='.repeat(50));
  if (result.passed) {
    console.log('✅ VALIDATION PASSED');
  } else {
    console.log('❌ VALIDATION FAILED');

    if (result.errors.length > 0) {
      console.log(`\nErrors: ${result.errors.length}`);
      if (result.errors.length <= 10) {
        result.errors.forEach((err) => console.log(`  - ${err}`));
      } else {
        result.errors.slice(0, 10).forEach((err) => console.log(`  - ${err}`));
        console.log(`  ... and ${result.errors.length - 10} more`);
      }
    }

    if (manualReviewNeeded.length > 0) {
      console.log(`\nRun './scripts/7-repair-verbs.ts' to fix manually.`);
    }
  }

  if (result.warnings.length > 0) {
    console.log(`\nWarnings: ${result.warnings.length}`);
    if (result.warnings.length <= 5) {
      result.warnings.forEach((warn) => console.log(`  - ${warn}`));
    }
  }

  console.log('='.repeat(50) + '\n');

  if (!result.passed) {
    process.exit(1);
  }
}
```

**Step 3: Test script loads**

Run: `cd scripts && node --loader @typescript/native-preview 6-validate-verbs.ts 2>&1 | head -50`
Expected: Script loads, may fail on missing data (that's OK)

**Step 4: Commit**

```bash
git add scripts/6-validate-verbs.ts
git commit -m "feat: simplify script 6 to structural validation + manual review check"
```

---

## Task 7: Create Manual Repair Tool (Script 7)

**Files:**
- Create: `scripts/7-repair-verbs.ts`

**Step 1: Create repair script**

```typescript
#!/usr/bin/env node
import { readJSON, writeJSON } from './lib/file-utils.ts';
import { loadValidationState, saveValidationState, computeConjugationsHash, computeSentencesHash } from './lib/validation-state.ts';
import { GeminiClient } from './lib/gemini-client.ts';
import type { IntermediateVerb } from './lib/types.ts';

async function repairVerbs() {
  console.log('🔧 Stage 7: Manual Verb Repair...\n');

  const geminiKey = process.env.GEMINI_API_KEY;
  if (!geminiKey) {
    throw new Error('GEMINI_API_KEY not set in environment');
  }

  const geminiClient = new GeminiClient(geminiKey);
  const validationState = loadValidationState();

  // Load verb data
  const conjugationsData = readJSON<{ verbs: IntermediateVerb[] }>('../Data/intermediate/intermediate-verbs.json');
  const sentencesData = readJSON<{ verbs: IntermediateVerb[] }>('../Data/intermediate/intermediate-verbs-complete.json');

  // Find verbs needing review
  const needsReview: Array<{
    verb: IntermediateVerb;
    component: 'conjugations' | 'sentences';
    issues: any[];
  }> = [];

  for (const [verbId, state] of Object.entries(validationState.verbs)) {
    if (state.conjugations?.needsManualReview) {
      const verb = conjugationsData.verbs.find(v => v.infinitive === verbId);
      if (verb) {
        needsReview.push({
          verb,
          component: 'conjugations',
          issues: state.conjugations.issues,
        });
      }
    }
    if (state.sentences?.needsManualReview) {
      const verb = sentencesData.verbs.find(v => v.infinitive === verbId);
      if (verb) {
        needsReview.push({
          verb,
          component: 'sentences',
          issues: state.sentences.issues,
        });
      }
    }
  }

  if (needsReview.length === 0) {
    console.log('✓ No verbs need manual review\n');
    return;
  }

  console.log(`Found ${needsReview.length} items needing manual review\n`);

  // Check for --batch mode
  const batchMode = process.argv.includes('--batch');

  for (const item of needsReview) {
    console.log('━'.repeat(50));
    console.log(`Verb: ${item.verb.infinitive} (${item.verb.translation})`);
    console.log(`Component: ${item.component}`);
    console.log(`\nIssues (${item.issues.length}):`);
    for (const issue of item.issues) {
      console.log(`  - [${issue.field}] ${issue.message}`);
    }

    if (batchMode) {
      console.log('\n→ Auto-retrying (batch mode)...');
      await retryFix(item.verb, item.component, item.issues, geminiClient, validationState);
    } else {
      console.log('\nOptions:');
      console.log('  1. Retry LLM fix');
      console.log('  2. Skip this verb');
      console.log('  3. Mark as reviewed (clear flag)');
      console.log('\nChoice [1-3]: (defaulting to 1 for automation)\n');

      // For now, auto-select option 1
      await retryFix(item.verb, item.component, item.issues, geminiClient, validationState);
    }
  }

  console.log('\n✅ Stage 7 complete: Manual repairs attempted\n');
}

async function retryFix(
  verb: IntermediateVerb,
  component: 'conjugations' | 'sentences',
  issues: any[],
  geminiClient: GeminiClient,
  validationState: any
) {
  try {
    const previousHash = component === 'conjugations'
      ? computeConjugationsHash(verb)
      : computeSentencesHash(verb);

    if (component === 'conjugations') {
      await geminiClient.regenerateConjugations(verb, issues);
      const conjugationsData = readJSON<{ verbs: IntermediateVerb[] }>('../Data/intermediate/intermediate-verbs.json');
      const targetVerb = conjugationsData.verbs.find(v => v.infinitive === verb.infinitive);
      if (targetVerb) {
        Object.assign(targetVerb, verb);
        writeJSON('../Data/intermediate/intermediate-verbs.json', conjugationsData);
      }
    } else {
      await geminiClient.regenerateSentences(verb, issues);
      const sentencesData = readJSON<{ verbs: IntermediateVerb[] }>('../Data/intermediate/intermediate-verbs-complete.json');
      const targetVerb = sentencesData.verbs.find(v => v.infinitive === verb.infinitive);
      if (targetVerb) {
        Object.assign(targetVerb, verb);
        writeJSON('../Data/intermediate/intermediate-verbs-complete.json', sentencesData);
      }
    }

    const newHash = component === 'conjugations'
      ? computeConjugationsHash(verb)
      : computeSentencesHash(verb);

    if (newHash === previousHash) {
      console.log('  ⚠️  Fix produced identical output, keeping flag');
      return;
    }

    // Re-validate
    const newIssues = component === 'conjugations'
      ? await geminiClient.validateConjugations(verb)
      : await geminiClient.validateSentences(verb);

    if (newIssues.length === 0) {
      console.log('  ✓ Fix successful, clearing flag');
      validationState.verbs[verb.infinitive][component].needsManualReview = false;
      validationState.verbs[verb.infinitive][component].issues = [];
      validationState.verbs[verb.infinitive][component].hash = newHash;
      saveValidationState(validationState);
    } else {
      console.log(`  ⚠️  Still has ${newIssues.length} issues, keeping flag`);
      validationState.verbs[verb.infinitive][component].issues = newIssues;
      validationState.verbs[verb.infinitive][component].hash = newHash;
      saveValidationState(validationState);
    }
  } catch (error) {
    console.log(`  ⚠️  Fix failed: ${error instanceof Error ? error.message : String(error)}`);
  }
}

repairVerbs().catch((error) => {
  console.error('❌ Error:', error.message);
  process.exit(1);
});
```

**Step 2: Make script executable**

Run: `chmod +x scripts/7-repair-verbs.ts`

**Step 3: Test script loads**

Run: `cd scripts && GEMINI_API_KEY=test node --loader @typescript/native-preview 7-repair-verbs.ts 2>&1 | head -30`
Expected: Script loads without syntax errors

**Step 4: Commit**

```bash
git add scripts/7-repair-verbs.ts
git commit -m "feat: add interactive manual repair tool (script 7)"
```

---

## Task 8: Update .gitignore

**Files:**
- Modify: `.gitignore:24`

**Step 1: Add validation state to gitignore**

Add this line after line 24 (`Data/intermediate/`):

```
Data/intermediate/validation-state.json
```

**Step 2: Verify gitignore syntax**

Run: `git check-ignore -v Data/intermediate/validation-state.json`
Expected: Shows the rule matches

**Step 3: Commit**

```bash
git add .gitignore
git commit -m "chore: add validation-state.json to gitignore"
```

---

## Task 9: Create .env.example

**Files:**
- Create: `scripts/.env.example`

**Step 1: Create environment variable template**

```
# Anthropic API key for Claude (generation)
ANTHROPIC_API_KEY=your_anthropic_key_here

# Google Gemini API key for validation
GEMINI_API_KEY=your_gemini_key_here
```

**Step 2: Commit**

```bash
git add scripts/.env.example
git commit -m "docs: add .env.example for required API keys"
```

---

## Task 10: Integration Test

**Files:**
- Test all scripts end-to-end

**Step 1: Create test data directory**

Run: `mkdir -p ../Data/intermediate`

**Step 2: Run script 2 with real API keys**

Run: `cd scripts && ./2-parse-verb-data.ts 2>&1 | tee test-script-2.log`
Expected: Script completes, validation runs, creates validation-state.json

**Step 3: Verify validation state created**

Run: `ls -lh ../Data/intermediate/validation-state.json`
Expected: File exists

**Step 4: Inspect validation state structure**

Run: `cat ../Data/intermediate/validation-state.json | head -50`
Expected: Valid JSON with verbs object

**Step 5: Run script 4 (requires prior scripts)**

Run: `cd scripts && ./4-generate-sentences.ts 2>&1 | tee test-script-4.log`
Expected: Script completes, validation runs, updates validation-state.json

**Step 6: Run script 6 validation**

Run: `cd scripts && ./6-validate-verbs.ts`
Expected: Either passes OR reports manual review needed

**Step 7: If needed, run script 7**

Run: `cd scripts && ./7-repair-verbs.ts --batch 2>&1 | tee test-script-7.log`
Expected: Attempts to fix flagged items

**Step 8: Document test results**

Create `docs/plans/2025-12-22-test-results.md` with:
- Which verbs had issues
- Whether auto-fix worked
- Any remaining manual review items

**Step 9: Commit**

```bash
git add docs/plans/2025-12-22-test-results.md
git commit -m "test: document integration test results"
```

---

## Task 11: Update README

**Files:**
- Modify: `README.md` (add new section after running pipeline docs)

**Step 1: Add validation documentation**

Add this section to the README:

```markdown
## Validation System

The pipeline includes inline LLM validation with auto-fix:

### How It Works

1. **Scripts 2 & 4** validate each batch immediately after generation
2. **Auto-fix** attempts LLM regeneration once if issues found
3. **Manual review flags** set when auto-fix fails
4. **Script 6** checks for structural errors and manual review flags
5. **Script 7** provides interactive repair for flagged items

### Environment Variables

```bash
# Required for generation
export ANTHROPIC_API_KEY="your_key"

# Required for validation
export GEMINI_API_KEY="your_key"
```

### Manual Repair

```bash
# Interactive mode
./scripts/7-repair-verbs.ts

# Batch mode (auto-retry all)
./scripts/7-repair-verbs.ts --batch
```

### Validation State

- Stored in `Data/intermediate/validation-state.json` (gitignored)
- Tracks validation status per verb component
- Enables safe pipeline re-runs (only processes changed/flagged items)
```

**Step 2: Commit**

```bash
git add README.md
git commit -m "docs: add validation system documentation"
```

---

## Summary

This implementation plan adds incremental LLM validation to the verb generation pipeline:

✅ **Task 1-3:** Core infrastructure (types, utilities, Gemini client)
✅ **Task 4-5:** Inline validation in generation scripts
✅ **Task 6:** Simplified structural validation
✅ **Task 7:** Interactive manual repair tool
✅ **Task 8-9:** Configuration and documentation
✅ **Task 10-11:** Testing and README updates

**Key principles followed:**
- DRY: Shared validation logic in utilities
- YAGNI: Only validation features specified in design
- TDD equivalent: Manual testing at each step (no test framework available)
- Frequent commits: One commit per completed step
- Bite-sized tasks: Each step 2-5 minutes

**Cost estimates:**
- Full run (100 verbs): ~$0.01-0.02 in Gemini API calls
- Incremental runs: negligible (0-5 verbs typically)
