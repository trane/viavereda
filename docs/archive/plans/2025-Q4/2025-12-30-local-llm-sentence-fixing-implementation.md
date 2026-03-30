# Local LLM Support for Sentence Fixing Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Add `--local` flag to `validate-and-fix.ts` to enable LM Studio (local LLM) as alternative to cloud-based Claude for sentence validation and fixing

**Architecture:** Extend `ClaudeValidationClient` to support multiple providers (anthropic/local) with unified interface, similar to how `LLMClient` was extended for sentence generation. Add CLI argument parsing to `validate-and-fix.ts` for provider selection. Maintain backward compatibility. When using anthropic provider, default to opus model internally.

**Tech Stack:** TypeScript, Node.js, Anthropic SDK, OpenAI-compatible API (LM Studio)

**Prerequisites:** LM Studio installed with model loaded, server running on `localhost:1234`

---

## Task 1: Add Provider Types and Config to ClaudeValidationClient

**Files:**
- Modify: `scripts/lib/claude-validation-client.ts:1-35`

**Step 1: Add provider types after existing interfaces**

After line 26 (`AnthropicResponse` interface), add:

```typescript
export type ValidationProvider = 'anthropic' | 'local';

export interface ValidationConfig {
  provider: ValidationProvider;
  anthropicApiKey?: string;
  localUrl?: string;
  localModel?: string;
  debug?: boolean;
  model?: ClaudeModel;
}
```

**Step 2: Verify types compile**

Run: `cd scripts && npm run typecheck`
Expected: No errors

**Step 3: Commit**

```bash
git add scripts/lib/claude-validation-client.ts
git commit -m "feat(validation): add provider types and config interface"
```

---

## Task 2: Update ClaudeValidationClient Constructor

**Files:**
- Modify: `scripts/lib/claude-validation-client.ts:29-45`

**Step 1: Update class properties**

Replace lines 29-33:
```typescript
private apiKey: string;
private model: string;
private modelType: ClaudeModel;
private debug: boolean;
```

With:
```typescript
private config: ValidationConfig;
private model: string;
private modelType: ClaudeModel;
private debug: boolean;
```

**Step 2: Update constructor to accept both signatures**

Replace lines 35-44:
```typescript
constructor(apiKey: string, debug: boolean = false, model: ClaudeModel = 'opus') {
  this.apiKey = apiKey;
  this.debug = debug;
  this.modelType = model;
  this.model = this.getModelId(model);

  if (this.debug) {
    console.log(`[DEBUG] ClaudeValidationClient initialized with model: ${model} (${this.model})`);
  }
}
```

With:
```typescript
constructor(config: string | ValidationConfig, debug: boolean = false, model: ClaudeModel = 'opus') {
  if (typeof config === 'string') {
    // Legacy mode: assume Anthropic
    this.config = {
      provider: 'anthropic',
      anthropicApiKey: config,
      debug,
      model,
    };
  } else {
    this.config = config;
  }
  
  this.debug = this.config.debug ?? false;
  this.modelType = this.config.model ?? 'opus';
  this.model = this.getModelId(this.modelType);
  
  this.validateConfig();

  if (this.debug) {
    console.log(`[DEBUG] ClaudeValidationClient initialized with provider: ${this.config.provider}, model: ${this.modelType} (${this.model})`);
  }
}
```

**Step 3: Add validateConfig method after constructor**

After the constructor, add:

```typescript
private validateConfig(): void {
  if (this.config.provider === 'anthropic') {
    if (!this.config.anthropicApiKey) {
      throw new Error('ANTHROPIC_API_KEY required when using anthropic provider');
    }
  }
  
  if (this.config.provider === 'local') {
    if (!this.config.localUrl) {
      throw new Error('LOCAL_LLM_URL required for local provider');
    }
  }
  
  if (!['anthropic', 'local'].includes(this.config.provider)) {
    throw new Error(
      `Invalid provider: ${this.config.provider}. Must be 'anthropic' or 'local'`
    );
  }
}
```

**Step 4: Verify it compiles**

Run: `cd scripts && npm run typecheck`
Expected: No errors

**Step 5: Commit**

```bash
git add scripts/lib/claude-validation-client.ts
git commit -m "feat(validation): update constructor to support provider config"
```

---

## Task 3: Add Local Provider callAPI Implementation

**Files:**
- Modify: `scripts/lib/claude-validation-client.ts:186-260`

**Step 1: Rename existing callAPI to callAPIAnthropic**

Replace line 186:
```typescript
private async callAPI(prompt: string, systemPrompt: string): Promise<string> {
```

With:
```typescript
private async callAPIAnthropic(prompt: string, systemPrompt: string): Promise<string> {
```

**Step 2: Update apiKey references in callAPIAnthropic**

Replace line 206:
```typescript
'x-api-key': this.apiKey,
```

With:
```typescript
'x-api-key': this.config.anthropicApiKey!,
```

**Step 3: Add callAPILocal method after callAPIAnthropic**

After the `callAPIAnthropic` method (after line 260), add:

```typescript
private async callAPILocal(prompt: string, systemPrompt: string): Promise<string> {
  const messages: any[] = [];
  
  if (systemPrompt) {
    messages.push({ role: 'system', content: systemPrompt });
  }
  messages.push({ role: 'user', content: prompt });

  const url = `${this.config.localUrl}/v1/chat/completions`;
  
  const maxRetries = 3;
  for (let attempt = 0; attempt <= maxRetries; attempt++) {
    try {
      const response = await fetch(url, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer dummy-key',
        },
        body: JSON.stringify({
          messages,
          temperature: 0.7,
          max_tokens: 4096,
        }),
      });

      if (!response.ok) {
        const errorText = await response.text();
        
        if (response.status === 429 && attempt < maxRetries) {
          const delay = Math.pow(2, attempt) * 1000;
          console.log(`  ⚠️  Rate limit (429): Retrying in ${delay}ms...`);
          await new Promise(resolve => setTimeout(resolve, delay));
          continue;
        }
        
        throw new Error(
          `Local LLM error (${response.status}): ${errorText}\n` +
          `URL: ${url}\nCheck that LM Studio is running`
        );
      }

      const data = await response.json();

      if (!data.choices?.[0]?.message?.content) {
        throw new Error(
          'Local LLM returned invalid response format. ' +
          'Expected: {choices: [{message: {content: "..."}}]}'
        );
      }

      const responseText = data.choices[0].message.content;

      if (this.debug) {
        console.log(`[DEBUG] Local response length: ${responseText.length} chars`);
        console.log(`[DEBUG] Token usage: ${data.usage?.prompt_tokens || 0} in, ${data.usage?.completion_tokens || 0} out`);
      }

      return responseText;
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
```

**Step 4: Add unified callAPI method**

After `callAPILocal`, add:

```typescript
private async callAPI(prompt: string, systemPrompt: string): Promise<string> {
  if (this.config.provider === 'anthropic') {
    return this.callAPIAnthropic(prompt, systemPrompt);
  } else {
    return this.callAPILocal(prompt, systemPrompt);
  }
}
```

**Step 5: Verify it compiles**

Run: `cd scripts && npm run typecheck`
Expected: No errors

**Step 6: Commit**

```bash
git add scripts/lib/claude-validation-client.ts
git commit -m "feat(validation): add local provider API implementation"
```

---

## Task 4: Add CLI Argument Parsing to validate-and-fix.ts

**Files:**
- Modify: `scripts/validate-and-fix.ts:1-40`

**Step 1: Add parseArgs import**

After line 17, add:

```typescript
import { parseArgs } from 'node:util';
```

**Step 2: Add CLI argument parsing after API key check**

Replace lines 22-32:
```typescript
async function validateAndFix() {
  console.log('🔍 Sentence Validation & Fix\n');

  // Check for API key
  const anthropicKey = process.env.ANTHROPIC_API_KEY;
  if (!anthropicKey) {
    throw new Error('ANTHROPIC_API_KEY not set in environment');
  }

  const debug = process.env.DEBUG === 'true';
  const validationClient = new ClaudeValidationClient(anthropicKey, debug);
```

With:
```typescript
async function opusValidateAndFix() {
  console.log('🔍 Validation & Fix\n');

  // Parse CLI arguments
  const { values } = parseArgs({
    options: {
      local: { type: 'boolean', default: false },
      all: { type: 'boolean', default: false },
    },
    strict: true,
    allowPositionals: false,
  });

  const useLocal = values.local ?? false;
  const validateAll = values.all ?? false;

  // Determine provider
  const provider = useLocal ? 'local' : 'anthropic';
  console.log(`🤖 Provider: ${provider === 'local' ? 'LM Studio (local)' : 'Claude (cloud)'}\n`);

  // Get config based on provider
  const debug = process.env.DEBUG === 'true';
  let validationClient: ClaudeValidationClient;

  if (provider === 'anthropic') {
    const anthropicKey = process.env.ANTHROPIC_API_KEY;
    if (!anthropicKey) {
      throw new Error('ANTHROPIC_API_KEY not set in environment');
    }
    validationClient = new ClaudeValidationClient(anthropicKey, debug);
  } else {
    const localUrl = process.env.LOCAL_LLM_URL || 'http://localhost:1234';
    const localModel = process.env.LOCAL_LLM_MODEL || 'Qwen3-32B';
    
    console.log(`📡 Local LLM URL: ${localUrl}`);
    console.log(`🧠 Model: ${localModel}\n`);
    
    validationClient = new ClaudeValidationClient({
      provider: 'local',
      localUrl,
      localModel,
      debug,
      model: 'opus', // Use 'opus' as default quality level
    });
  }
```

**Step 3: Remove old validateAll parsing**

Delete lines 38-39:
```typescript
// Parse command line arguments
const validateAll = process.argv.includes('--all');
```

(Already handled in parseArgs above)

**Step 4: Verify it compiles**

Run: `cd scripts && npm run typecheck`
Expected: No errors

**Step 5: Commit**

```bash
git add scripts/opus-validate-and-fix.ts
git commit -m "feat(validation): add provider selection CLI to opus-validate-and-fix"
```

---

## Task 5: Update Script Documentation

**Files:**
- Modify: `scripts/validate-and-fix.ts:1-16`

**Step 1: Update header comments**

Replace lines 1-16:
```typescript
#!/usr/bin/env node
/**
 * Sentence Validation and Fixing - Pipeline Step 6
 *
 * This script:
 * 1. Finds verbs with structural validation errors
 * 2. Validates those verbs with LLM for quality (cloud or local)
 * 3. Automatically fixes issues and writes back to source files
 * 4. Does NOT retry multiple times (fail fast for manual review)
 *
 * Usage:
 *   node validate-and-fix.ts                   # Fix with cloud provider (default)
 *   node validate-and-fix.ts --local           # Fix with local LLM (LM Studio)
 *   node validate-and-fix.ts --all             # Validate ALL verbs (expensive!)
 *   node validate-and-fix.ts --local --all     # All verbs with local LLM
 *
 * Returns exit code 0 if all fixed, 1 if some still have issues
 */
```

With:
```typescript
#!/usr/bin/env node
/**
 * Validate and Fix Sentences - Pipeline Step 6
 *
 * This script:
 * 1. Finds verbs with structural validation errors
 * 2. Validates those verbs with LLM for quality (cloud or local)
 * 3. Automatically fixes issues and writes back to source files
 * 4. Does NOT retry multiple times (fail fast for manual review)
 *
 * Usage:
 *   node validate-and-fix.ts                   # Fix with cloud provider (default)
 *   node validate-and-fix.ts --local           # Fix with local LLM (LM Studio)
 *   node validate-and-fix.ts --all             # Validate ALL verbs (expensive!)
 *   node validate-and-fix.ts --local --all     # All verbs with local LLM
 *
 * Environment Variables:
 *   ANTHROPIC_API_KEY - Required for cloud provider (uses Claude Opus)
 *   LOCAL_LLM_URL     - Local LLM endpoint (default: http://localhost:1234)
 *   LOCAL_LLM_MODEL   - Model name for logging (default: Qwen3-32B)
 *   DEBUG             - Enable debug logging (true/false)
 *
 * Returns exit code 0 if all fixed, 1 if some still have issues
 */
```

**Step 2: Commit**

```bash
git add scripts/validate-and-fix.ts
git commit -m "docs(validation): update script header with local provider usage"
```

---

## Task 6: Update run-pipeline.ts to Support Local Provider

**Files:**
- Modify: `scripts/run-pipeline.ts:1-50`

**Step 1: Add local provider support to cloud validation step**

Find the section around line 194 (after sentence validation):

Replace:
```typescript
// OPTIONAL QUALITY PASS
if (useCloudValidation && !sentenceValidSuccess) {
  console.log('\n=== Cloud Quality Pass ===\n');
```

With:
```typescript
// OPTIONAL QUALITY PASS
if (useCloudValidation && !sentenceValidSuccess) {
  const providerName = useLocalLLM ? 'Local LLM' : 'Cloud';
  console.log(`\n=== ${providerName} Quality Pass ===\n`);
```

**Step 2: Pass local flag to validate-and-fix**

Find around line 200, replace:
```typescript
const validationArgs: string[] = [];
const validationSuccess = await runScript('./validate-and-fix.ts', 'validate-and-fix', validationArgs);
```

With:
```typescript
const validationArgs: string[] = useLocalLLM ? ['--local'] : [];
const validationSuccess = await runScript('./validate-and-fix.ts', 'validate-and-fix', validationArgs);
```

**Step 3: Verify it compiles**

Run: `cd scripts && npm run typecheck`
Expected: No errors

**Step 4: Commit**

```bash
git add scripts/run-pipeline.ts
git commit -m "feat(pipeline): pass local provider flag to validation step"
```

---

## Task 7: Test Local Provider Integration

**Files:**
- Test: Manual testing with LM Studio

**Step 1: Start LM Studio server**

1. Open LM Studio
2. Load a model (e.g., Qwen3-32B-Instruct)
3. Start server on `localhost:1234`
4. Verify server is running: `curl http://localhost:1234/v1/models`

**Step 2: Test local validation client directly**

Create test script `scripts/test-local-validation.ts`:

```typescript
#!/usr/bin/env node
import { ClaudeValidationClient } from './lib/claude-validation-client.ts';
import { readJSON } from './lib/file-utils.ts';
import type { IntermediateVerb } from './lib/types.ts';

async function testLocalValidation() {
  console.log('🧪 Testing Local Validation Client\n');

  // Load one verb for testing
  const data = readJSON<{ verbs: IntermediateVerb[] }>(
    '../Data/intermediate/intermediate-verbs-complete.json'
  );
  const testVerb = data.verbs[0];

  console.log(`Testing with verb: ${testVerb.infinitive}\n`);

  // Create local validation client
  const client = new ClaudeValidationClient({
    provider: 'local',
    localUrl: process.env.LOCAL_LLM_URL || 'http://localhost:1234',
    localModel: process.env.LOCAL_LLM_MODEL || 'Qwen3-32B',
    debug: true,
    model: 'opus',
  });

  // Test validation
  console.log('Running validation...\n');
  const issues = await client.validateSentences(testVerb);

  console.log(`\nValidation complete!`);
  console.log(`Found ${issues.length} issues`);

  if (issues.length > 0) {
    console.log('\nIssues:');
    for (const issue of issues.slice(0, 3)) {
      console.log(`  - [${issue.field}] ${issue.message}`);
    }
  }
}

testLocalValidation().catch(console.error);
```

Run: `cd scripts && node test-local-validation.ts`
Expected: Successfully validates with local LLM, shows issues if any

**Step 3: Test validate-and-fix with --local flag**

Run: `cd scripts && node validate-and-fix.ts --local`
Expected: 
- Shows "Provider: LM Studio (local)"
- Shows local URL and model
- Validates verbs with local LLM
- Attempts fixes with local LLM

**Step 4: Compare with cloud provider**

Run: `cd scripts && node validate-and-fix.ts`
Expected: 
- Shows "Provider: Claude (cloud)"
- Validates with Anthropic API
- Produces similar quality results

**Step 5: Clean up test script**

```bash
rm scripts/test-local-validation.ts
```

**Step 6: Commit verification notes**

```bash
git add .
git commit -m "test(validation): verify local provider integration works"
```

---

## Task 8: Update Documentation

**Files:**
- Modify: `scripts/README.md`
- Modify: `docs/PRD.md` (if exists)

**Step 1: Update scripts README**

Add to the "Validation & Fixing" section in `scripts/README.md`:

```markdown
### Sentence Validation & Fixing

The validation step can use either cloud or local LLM:

```bash
# Validate and fix with cloud provider (default, uses Claude Opus)
node validate-and-fix.ts

# Validate and fix with local LLM (free, requires LM Studio)
node validate-and-fix.ts --local

# Validate ALL verbs (expensive)
node validate-and-fix.ts --all

# Validate all with local LLM
node validate-and-fix.ts --local --all
```

**Provider Configuration:**

- **Cloud (default):** Requires `ANTHROPIC_API_KEY`, uses Claude Opus internally
- **Local:** Requires LM Studio running on `localhost:1234`
  - Set `LOCAL_LLM_URL` to override endpoint
  - Set `LOCAL_LLM_MODEL` to customize model name in logs

**When to use local:**
- Development iteration and testing
- Cost-free validation for large batches
- Offline work without API access

**When to use cloud:**
- Production/final quality validation
- Maximum accuracy on difficult edge cases
- When local model quality is insufficient
```

**Step 2: Update pipeline documentation**

Add to run-pipeline section:

```markdown
### Running the Full Pipeline

```bash
# Full pipeline with cloud providers (default)
node run-pipeline.ts

# Full pipeline with local LLM for generation and validation
node run-pipeline.ts --local

# With cloud validation quality pass
node run-pipeline.ts --cloud-validation

# Local generation + cloud validation quality pass
node run-pipeline.ts --local --cloud-validation
```

The `--local` flag applies to both:
- Sentence generation (Step 4)
- Validation & fixing (Step 6, if triggered)

The `--cloud-validation` flag enables an optional quality pass using Claude Opus.
```

**Step 3: Commit documentation**

```bash
git add scripts/README.md
git commit -m "docs(validation): add local provider documentation"
```

---

## Task 9: Final Verification

**Files:**
- Test: All validation scripts

**Step 1: Run full test suite**

```bash
cd scripts

# Test compilation
npm run typecheck

# Test with local provider (small batch)
node validate-and-fix.ts --local

# Test with cloud provider (if API key available)
node validate-and-fix.ts
```

Expected: All compile successfully, both providers work

**Step 2: Test full pipeline with local**

```bash
# Run pipeline with local generation and validation
node run-pipeline.ts --local --cloud-validation
```

Expected: Pipeline completes successfully using local LLM

**Step 3: Verify backward compatibility**

```bash
# Existing code should still work
node validate-and-fix.ts
```

Expected: Works exactly as before (uses cloud provider with Claude Opus)

**Step 4: Final commit**

```bash
git add .
git commit -m "feat(validation): complete local LLM provider support"
```

---

## Verification Checklist

- [ ] `ValidationConfig` and `ValidationProvider` types added
- [ ] `ClaudeValidationClient` constructor accepts both string and config
- [ ] Legacy single-string constructor still works (backward compatibility)
- [ ] `validateConfig()` validates both provider types
- [ ] `callAPILocal()` implements OpenAI-compatible calls
- [ ] `callAPI()` routes to correct provider
- [ ] CLI parsing added to `opus-validate-and-fix.ts`
- [ ] `--local` flag works correctly
- [ ] Environment variables respected (LOCAL_LLM_URL, LOCAL_LLM_MODEL)
- [ ] Error messages are helpful and provider-specific
- [ ] Debug logging shows provider and model info
- [ ] Documentation updated with usage examples
- [ ] Full pipeline `--local` flag propagates to validation
- [ ] Tests pass with both providers
- [ ] No breaking changes to existing code

---

## Success Criteria

1. ✅ `node validate-and-fix.ts --local` validates with LM Studio
2. ✅ `node validate-and-fix.ts` still works with cloud provider (default, uses Claude Opus)
3. ✅ Quality of validation comparable between providers
4. ✅ Error handling graceful for both providers
5. ✅ Documentation clear on when to use each provider
6. ✅ Pipeline integration seamless with `--local` and `--cloud-validation` flags

---

## Notes

### Architecture Decision: Extend ClaudeValidationClient vs New Class

**Chose:** Extend existing `ClaudeValidationClient`

**Why:**
- Maintains single interface for validation operations
- Mirrors successful `LLMClient` pattern from sentence generation
- Backward compatible with existing code
- Minimal code duplication
- Easy to add more providers in future

### Provider Quality Comparison

- **Cloud (Claude Opus):** Highest accuracy, best for edge cases, costs $$
- **Local (Qwen3-32B):** Good accuracy, free, requires local setup
- Recommend: Use local for dev/testing, cloud for production validation

**Note:** Opus is an implementation detail when using the cloud provider. Users interact with "cloud" vs "local", not "opus" vs "local".

### Future Enhancements

- [ ] Add provider quality benchmarks
- [ ] Support model selection via CLI (`--model sonnet`, `--model opus`)
- [ ] Add Gemini as third provider option
- [ ] Cache validation results to avoid redundant calls
- [ ] Parallel validation with multiple providers for comparison
