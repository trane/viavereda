# Local LLM Support Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Add `--local` flag to enable LM Studio (local LLM) as alternative to Claude API for sentence generation

**Architecture:** Extend existing `LLMClient` class to support multiple providers (anthropic/local) with unified interface. Add CLI argument parsing to scripts for provider selection. Maintain backward compatibility with existing code.

**Tech Stack:** TypeScript, Node.js, Anthropic SDK, OpenAI-compatible API (LM Studio)

**Prerequisites:** LM Studio installed with Qwen3-32B-Instruct-4bit loaded, server running on `localhost:1234`

---

## Task 1: Add Provider Types and Config Interface

**Files:**
- Modify: `scripts/lib/llm-client.ts:1-30`

**Step 1: Add new types at top of file**

After existing interfaces (around line 23), add:

```typescript
export type LLMProvider = 'anthropic' | 'local';

export interface LLMConfig {
  provider: LLMProvider;
  anthropicApiKey?: string;
  localUrl?: string;
  localModel?: string;
}
```

**Step 2: Verify types compile**

Run: `cd scripts && npx tsc --noEmit lib/llm-client.ts`
Expected: No errors

**Step 3: Commit**

```bash
git add scripts/lib/llm-client.ts
git commit -m "feat(llm): add provider types and config interface"
```

---

## Task 2: Update LLMClient Constructor

**Files:**
- Modify: `scripts/lib/llm-client.ts:28-33`

**Step 1: Update class properties**

Replace:
```typescript
private apiKey: string;
private model: string = 'claude-sonnet-4-20250514';
```

With:
```typescript
private config: LLMConfig;
private model: string = 'claude-sonnet-4-20250514';
```

**Step 2: Update constructor to accept both signatures**

Replace:
```typescript
constructor(apiKey: string) {
  this.apiKey = apiKey;
}
```

With:
```typescript
constructor(config: string | LLMConfig) {
  if (typeof config === 'string') {
    // Legacy mode: assume Anthropic
    this.config = {
      provider: 'anthropic',
      anthropicApiKey: config,
    };
  } else {
    this.config = config;
  }
  this.validateConfig();
}
```

**Step 3: Add validateConfig method**

After constructor, add:

```typescript
private validateConfig(): void {
  if (this.config.provider === 'anthropic') {
    if (!this.config.anthropicApiKey) {
      throw new Error(
        'ANTHROPIC_API_KEY required when using anthropic provider'
      );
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

**Step 4: Update sendMessage to use this.config**

In `sendMessage` method, replace `this.apiKey` with `this.config.anthropicApiKey!`

**Step 5: Verify it compiles**

Run: `cd scripts && npx tsc --noEmit lib/llm-client.ts`
Expected: No errors

**Step 6: Commit**

```bash
git add scripts/lib/llm-client.ts
git commit -m "feat(llm): update constructor to support config object"
```

---

## Task 3: Add Local Provider Method

**Files:**
- Modify: `scripts/lib/llm-client.ts` (after sendMessage method)

**Step 1: Rename existing sendMessage to sendMessageAnthropic**

Rename `sendMessage` to `sendMessageAnthropic` (make it private)

**Step 2: Add sendMessageLocal method**

After `sendMessageAnthropic`, add:

```typescript
private async sendMessageLocal(
  userMessage: string,
  systemPrompt?: string
): Promise<LLMResponse> {
  const messages: any[] = [];
  
  if (systemPrompt) {
    messages.push({ role: 'system', content: systemPrompt });
  }
  messages.push({ role: 'user', content: userMessage });

  const url = `${this.config.localUrl}/v1/chat/completions`;
  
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
    throw new Error(
      `Local LLM error (${response.status}): ${errorText}\n` +
      `URL: ${url}\n` +
      `Check that LM Studio server is running.`
    );
  }

  const data = await response.json();
  const content = data.choices?.[0]?.message?.content;
  
  if (!content) {
    throw new Error(
      'Local LLM returned invalid response format. ' +
      'Expected: choices[0].message.content'
    );
  }
  
  return {
    content,
    usage: data.usage || {
      input_tokens: 0,
      output_tokens: 0,
    },
  };
}
```

**Step 3: Add new public sendMessage that routes**

Add new public method:

```typescript
async sendMessage(
  userMessage: string,
  systemPrompt?: string
): Promise<LLMResponse> {
  if (this.config.provider === 'anthropic') {
    return this.sendMessageAnthropic(userMessage, systemPrompt);
  } else {
    return this.sendMessageLocal(userMessage, systemPrompt);
  }
}
```

**Step 4: Verify it compiles**

Run: `cd scripts && npx tsc --noEmit lib/llm-client.ts`
Expected: No errors

**Step 5: Commit**

```bash
git add scripts/lib/llm-client.ts
git commit -m "feat(llm): add local provider implementation with routing"
```

---

## Task 4: Update generate-sentences.ts for Provider Selection

**Files:**
- Modify: `scripts/generate-sentences.ts:1-50`

**Step 1: Add parseArgs import**

At top of file, add to imports:

```typescript
import { parseArgs } from 'node:util';
```

**Step 2: Add argument parsing before main()**

After imports, before existing code, add:

```typescript
// Parse CLI arguments
const { values } = parseArgs({
  options: {
    test: { type: 'boolean' },
    limit: { type: 'string' },
    local: { type: 'boolean' },
    provider: { type: 'string' },
    'local-url': { type: 'string' },
  },
});
```

**Step 3: Add provider detection logic**

After parseArgs, add:

```typescript
// Determine provider (priority: CLI flag > env var > default)
let provider: LLMProvider = 'anthropic';
if (values.local) {
  provider = 'local';
} else if (values.provider) {
  provider = values.provider as LLMProvider;
} else if (process.env.LLM_PROVIDER) {
  provider = process.env.LLM_PROVIDER as LLMProvider;
}

// Build config
const llmConfig: LLMConfig = {
  provider,
  anthropicApiKey: process.env.ANTHROPIC_API_KEY,
  localUrl: values['local-url'] || 
            process.env.LOCAL_LLM_URL || 
            'http://localhost:1234',
  localModel: process.env.LOCAL_LLM_MODEL || 'Qwen3-32B',
};
```

**Step 4: Add import for types**

Add to type imports at top:

```typescript
import type { LLMProvider, LLMConfig } from './lib/llm-client.ts';
```

**Step 5: Verify it compiles**

Run: `cd scripts && npx tsc --noEmit generate-sentences.ts`
Expected: No errors

**Step 6: Commit**

```bash
git add scripts/generate-sentences.ts
git commit -m "feat(llm): add CLI argument parsing for provider selection"
```

---

## Task 5: Update LLMClient Instantiation in generate-sentences.ts

**Files:**
- Modify: `scripts/generate-sentences.ts` (find where `new LLMClient` is called)

**Step 1: Find existing LLMClient instantiation**

Search for: `new LLMClient(process.env.ANTHROPIC_API_KEY`

**Step 2: Replace with config-based instantiation**

Replace:
```typescript
const llmClient = new LLMClient(process.env.ANTHROPIC_API_KEY!);
```

With:
```typescript
const llmClient = new LLMClient(llmConfig);

// Log which provider is being used
const providerEmoji = provider === 'local' ? '🏠' : '☁️';
const modelInfo = provider === 'local' && llmConfig.localModel 
  ? ` (${llmConfig.localModel})` 
  : '';
console.log(`${providerEmoji} Using ${provider} provider${modelInfo}\n`);
```

**Step 3: Test with Anthropic (backward compatibility)**

Run: `cd scripts && node generate-sentences.ts --test`
Expected: Uses Claude, generates sentences successfully

**Step 4: Commit**

```bash
git add scripts/generate-sentences.ts
git commit -m "feat(llm): use config-based LLMClient instantiation"
```

---

## Task 6: Update opus-validate-and-fix.ts

**Files:**
- Modify: `scripts/opus-validate-and-fix.ts`

**Step 1: Apply same changes as generate-sentences.ts**

1. Add parseArgs import
2. Add CLI argument parsing
3. Add provider detection logic
4. Update LLMClient instantiation
5. Add provider logging

(Follow exact pattern from Task 4 and Task 5)

**Step 2: Verify it compiles**

Run: `cd scripts && npx tsc --noEmit opus-validate-and-fix.ts`
Expected: No errors

**Step 3: Commit**

```bash
git add scripts/opus-validate-and-fix.ts
git commit -m "feat(llm): add provider selection to opus-validate-and-fix"
```

---

## Task 7: Test Local Provider Integration

**Files:**
- None (testing only)

**Prerequisites:** LM Studio running with model loaded on `localhost:1234`

**Step 1: Test local connection with simple generation**

Run: `cd scripts && node generate-sentences.ts --test --local --limit 1`
Expected: 
- Shows "🏠 Using local provider (Qwen3-32B)"
- Generates sentence for one verb
- No errors

**Step 2: Compare local vs Claude output**

Run both:
```bash
cd scripts
node generate-sentences.ts --test --limit 2  # Claude
node generate-sentences.ts --test --limit 2 --local  # Local
```

Compare the generated sentences in `Data/source/sentences/`

**Step 3: Test error handling (LM Studio not running)**

Stop LM Studio, then:
```bash
cd scripts && node generate-sentences.ts --test --local --limit 1
```

Expected: Clear error message mentioning LM Studio and localhost:1234

**Step 4: Test legacy constructor still works**

Check that any other scripts using `new LLMClient(apiKey)` still work.

---

## Task 8: Final Verification and Documentation

**Files:**
- Create: `scripts/README.md` (or update existing)

**Step 1: Run full test suite**

Run: `cd scripts && npm test` (if tests exist)
Expected: All tests pass

**Step 2: Document usage in README**

Add to scripts README:

```markdown
## LLM Provider Options

### Using Claude (default)
```bash
export ANTHROPIC_API_KEY=sk-ant-...
node generate-sentences.ts
```

### Using Local LLM (LM Studio)
```bash
# Start LM Studio with Qwen3-32B-Instruct-4bit on localhost:1234
node generate-sentences.ts --local
```

### Environment Variables
- `ANTHROPIC_API_KEY` - Claude API key
- `LLM_PROVIDER` - Set to 'local' or 'anthropic'
- `LOCAL_LLM_URL` - Local server URL (default: http://localhost:1234)
- `LOCAL_LLM_MODEL` - Model name for logging (default: Qwen3-32B)
```

**Step 3: Final commit**

```bash
git add scripts/README.md
git commit -m "docs: add LLM provider usage documentation"
```

**Step 4: Push changes**

```bash
git push origin <branch-name>
```

---

## Verification Checklist

Use @superpowers:verification-before-completion after Task 8:

- [ ] Claude provider works: `node generate-sentences.ts --test`
- [ ] Local provider works: `node generate-sentences.ts --test --local`
- [ ] Legacy constructor works (backward compatibility)
- [ ] Error handling works (wrong URL, no API key, etc.)
- [ ] Both providers generate valid JSON
- [ ] Documentation is clear and complete
- [ ] All changes committed with meaningful messages

---

## Notes

- LM Studio must be running before using `--local`
- Recommended model: Qwen3-32B-Instruct-4bit (MLX format)
- Local provider has no rate limits (unlike Claude)
- JSON parsing uses same `generateJSON<T>()` method for both providers
