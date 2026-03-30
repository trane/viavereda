# Migration Guide: Switching to OAuth/ADC

## Before (API Key)

```typescript
import { GeminiClient } from './lib/gemini-client.ts';

const apiKey = process.env.GEMINI_API_KEY;
if (!apiKey) {
  throw new Error('GEMINI_API_KEY not set');
}

const client = new GeminiClient(apiKey, true);
```

## After (OAuth/ADC)

```typescript
import { GeminiClient } from './lib/gemini-client.ts';

// No API key needed!
const client = new GeminiClient({
  useAuth: true,
  debug: true
});
```

## Benefits

- ✅ No environment variables to manage
- ✅ No API keys to rotate or secure
- ✅ Works automatically after `gcloud auth application-default login`
- ✅ Same credentials work for all Google Cloud services
- ✅ Better audit logging in Google Cloud Console

## Example: Updating generate-sentences.ts

Find this pattern:
```typescript
const client = new GeminiClient(process.env.GEMINI_API_KEY!);
```

Replace with:
```typescript
const client = new GeminiClient({ useAuth: true });
```

That's it! No other changes needed.

## Backward Compatibility

The old API key method still works:

```typescript
// Old style (still supported)
const client = new GeminiClient(apiKey);

// New style with API key
const client = new GeminiClient({ apiKey });

// New style with OAuth
const client = new GeminiClient({ useAuth: true });
```

## Team Setup

Each team member runs once:
```bash
gcloud auth application-default login
```

Then all scripts work automatically without sharing API keys!
