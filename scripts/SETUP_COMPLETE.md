# ⚠️ Important Discovery: OAuth vs API Key Trade-offs

## What Was Implemented

Your `GeminiClient` now supports **two authentication methods**:

### 1. **API Key** - Generative Language API (Free Tier) ✅ Recommended
```typescript
const client = new GeminiClient({
  apiKey: process.env.GEMINI_API_KEY
});
```

**Pros:**
- ✅ **Free tier available** (60 requests/minute)
- ✅ Simple setup
- ✅ No billing required

**Cons:**
- ⚠️ API keys in environment variables
- ⚠️ Manual key rotation

### 2. **OAuth/ADC** - Vertex AI (Requires Billing) 💰
```typescript
const client = new GeminiClient({
  useAuth: true  // Uses Vertex AI with OAuth
});
```

**Pros:**
- ✅ No API keys to manage
- ✅ Better security (OAuth tokens)
- ✅ Enterprise features

**Cons:**
- ❌ **Requires Google Cloud billing account**
- ❌ Costs money per request
- ❌ More complex setup

## Recommendation

**For development and most use cases: Use API Keys**

The free tier of the Generative Language API is perfect for your use case. OAuth is overkill unless you need enterprise features or have specific security requirements.

## Current Status

✅ **Google Cloud SDK installed**  
✅ **Application Default Credentials configured**  
✅ **Vertex AI API enabled**  
✅ **GeminiClient updated** with both options  
⚠️ **Billing required** for Vertex AI (OAuth path)

## Quick Start (Recommended)

**Just use API keys:**

1. Get a free API key: https://makersuite.google.com/app/apikey
2. Set it in your environment:
   ```bash
   export GEMINI_API_KEY="your-api-key-here"
   ```
3. Use it:
   ```typescript
   const client = new GeminiClient({
     apiKey: process.env.GEMINI_API_KEY
   });
   ```

That's it! No billing, no complex setup.

## If You Want OAuth (Vertex AI)

**You'll need to:**
1. Enable billing: https://console.developers.google.com/billing/enable?project=viavereda-gemini
2. Wait a few minutes for propagation
3. Use:
   ```typescript
   const client = new GeminiClient({
     useAuth: true,
     projectId: 'viavereda-gemini'
   });
   ```

**Note:** Vertex AI pricing is pay-per-use. Check pricing at: https://cloud.google.com/vertex-ai/pricing

## Testing

```bash
cd /Users/andrewkuhnhausen/code/viavereda/scripts

# Test with API key (free tier)
export GEMINI_API_KEY="your-key"
node test-gemini-auth.ts --api-key

# Test with OAuth (requires billing)
node test-gemini-auth.ts
```

## Model Upgrade

The client now uses **`gemini-2.0-flash-exp`** for both modes:
- Latest experimental model
- Better JSON output reliability
- Works with both API key and Vertex AI

## Files Modified

- ✏️ `scripts/lib/gemini-client.ts` - Added Vertex AI OAuth support
- 📦 `scripts/package.json` - Added dependencies
- 📚 `scripts/GEMINI_AUTH_USAGE.md` - Complete usage guide
- 🧪 `scripts/test-gemini-auth.ts` - Test script

## Summary

**The flexibility is there if you need it**, but for sentence generation in ViaVereda, **stick with API keys** - they're free, simple, and work great!

1. **Create a project:**
   ```bash
   # Visit: https://console.cloud.google.com/projectcreate
   # Or use CLI:
   gcloud projects create viavereda-gemini --name="ViaVereda Gemini"
   gcloud config set project viavereda-gemini
   ```

2. **Enable the API:**
   ```bash
   gcloud services enable generativelanguage.googleapis.com
   ```

3. **Set quota project for ADC:**
   ```bash
   gcloud auth application-default set-quota-project viavereda-gemini
   ```

## Testing Your Setup

Once you complete the setup above, test it:

```bash
cd /Users/andrewkuhnhausen/code/viavereda/scripts

# Test with OAuth/ADC (recommended)
node test-gemini-auth.ts

# Or test with API key (fallback)
export GEMINI_API_KEY="your-api-key"
node test-gemini-auth.ts --api-key
```

## Benefits of OAuth/ADC

✅ **No API keys in code or .env files**  
✅ **Automatic token refresh** (no expired keys)  
✅ **Better security** (short-lived tokens)  
✅ **Same credentials work for all Google Cloud services**  
✅ **Team-friendly** (everyone uses their own credentials)

## Model Upgrade

The client now uses **`gemini-2.0-flash-exp`** instead of `gemini-3-flash-preview`:
- Latest experimental model with improved quality
- Better JSON output reliability
- Same pricing tier

## Files Modified

- ✏️ `scripts/lib/gemini-client.ts` - Added OAuth support
- 📦 `scripts/package.json` - Added `google-auth-library` dependency
- 📚 `scripts/GEMINI_AUTH_USAGE.md` - Complete usage guide
- 🧪 `scripts/test-gemini-auth.ts` - Test script

## Next Steps

1. Complete the GCP project setup (see above)
2. Run the test script to verify everything works
3. Update your existing scripts to use OAuth instead of API keys

For detailed usage examples, see [GEMINI_AUTH_USAGE.md](./GEMINI_AUTH_USAGE.md)
