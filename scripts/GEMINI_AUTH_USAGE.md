# Gemini Client Authentication Guide

The `GeminiClient` supports two authentication methods. **For most users, API keys are recommended.**

## Authentication Methods

### Option 1: API Key (Recommended) ⭐

**Best for:** Development, testing, and production (free tier available)

```typescript
import { GeminiClient } from './lib/gemini-client.ts';

const client = new GeminiClient({
  apiKey: process.env.GEMINI_API_KEY,
  debug: true
});
```

**Setup:**
1. Get free API key: https://makersuite.google.com/app/apikey
2. Set environment variable:
   ```bash
   export GEMINI_API_KEY="your-api-key-here"
   ```

**Pros:**
- ✅ **Free tier:** 60 requests/minute, 1500 requests/day
- ✅ Simple setup
- ✅ No billing required
- ✅ Perfect for development

**Cons:**
- ⚠️ API keys in environment (secure with .env files)
- ⚠️ Manual rotation if compromised

### Option 2: OAuth/ADC via Vertex AI (Enterprise)

**Best for:** Enterprise deployments with strict security requirements

**⚠️ Requires Google Cloud billing account**

**Setup:**
```bash
# Install gcloud CLI (if not already installed)
brew install --cask google-cloud-sdk

# Authenticate with your Google account
gcloud auth application-default login

# Enable the Generative Language API
gcloud services enable generativelanguage.googleapis.com

# This creates credentials at:
# ~/.config/gcloud/application_default_credentials.json
```

**Usage:**
```typescript
import { GeminiClient } from './lib/gemini-client.ts';

// Uses your gcloud credentials automatically
const client = new GeminiClient({
  useAuth: true,
  debug: true
});
```

### Option 3: Service Account (CI/CD)

For automated systems, use a service account JSON file.

**Setup:**
1. Go to [Google Cloud Console](https://console.cloud.google.com/)
2. Create a service account
3. Grant "Generative Language User" role
4. Download JSON key file to `scripts/service-account-key.json`
5. **Important:** Add `service-account-key.json` to `.gitignore`!

**Usage:**
```typescript
import { GeminiClient } from './lib/gemini-client.ts';

const client = new GeminiClient({
  useAuth: true,
  serviceAccountPath: './service-account-key.json',
  debug: true
});
```

## Example: Testing the Setup

```bash
# Create a test script
cat > test-gemini-auth.ts << 'EOF'
import { GeminiClient } from './lib/gemini-client.ts';

const client = new GeminiClient({
  useAuth: true,  // Use OAuth instead of API key
  debug: true
});

// Test with a simple validation (reuse existing method)
const testVerb = {
  infinitive: 'ser',
  translation: 'to be',
  isIrregular: true,
  cefrLevel: 'A1' as const,
  conjugations: {
    presente: {
      eu: 'sou',
      voce_ele_ela: 'é',
      nos: 'somos',
      voces_eles_elas: 'são'
    }
    // ... other tenses
  },
  sentenceTemplates: {}
};

const issues = await client.validateConjugations(testVerb);
console.log('Validation result:', issues);
EOF

# Run the test
node test-gemini-auth.ts
```

## Troubleshooting

### "Failed to obtain access token"
```bash
# Re-authenticate
gcloud auth application-default login
```

### "Permission denied"
```bash
# Enable the API
gcloud services enable generativelanguage.googleapis.com

# Check your project
gcloud config get-value project
```

### "quota exceeded"
- ADC uses the same quotas as API keys
- Check your [Google Cloud quotas](https://console.cloud.google.com/apis/api/generativelanguage.googleapis.com/quotas)

## Benefits of ADC

✅ **No API keys in code or environment variables**  
✅ **Same credentials work across all Google Cloud services**  
✅ **Automatic token refresh**  
✅ **Better security (short-lived tokens)**  
✅ **Easy team collaboration (everyone uses their own credentials)**

## Migration Path

1. **Development**: Use ADC (`useAuth: true`)
2. **Production/CI**: Use service account
3. **Fallback**: Keep API key support for simple cases
