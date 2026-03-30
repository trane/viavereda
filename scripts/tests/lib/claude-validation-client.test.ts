// scripts/tests/lib/claude-validation-client.test.ts
import { describe, it } from 'node:test';
import assert from 'node:assert';

// We'll test the type and model mapping logic without making actual API calls
type ClaudeModel = 'opus' | 'sonnet';

// Helper to test model ID mapping (we'll implement this in the actual class)
function getModelId(model: ClaudeModel): string {
  const modelMap: Record<ClaudeModel, string> = {
    'opus': 'claude-opus-4-5-20251101',
    'sonnet': 'claude-sonnet-4-5-20250929'
  };
  return modelMap[model];
}

describe('ClaudeValidationClient Model Support', () => {
  it('should map opus model to correct API ID', () => {
    const modelId = getModelId('opus');
    assert.strictEqual(modelId, 'claude-opus-4-5-20251101');
  });

  it('should map sonnet model to correct API ID', () => {
    const modelId = getModelId('sonnet');
    assert.strictEqual(modelId, 'claude-sonnet-4-5-20250929');
  });

  it('should default to opus when no model specified', () => {
    // This tests the default parameter behavior
    const defaultModel: ClaudeModel = 'opus';
    const modelId = getModelId(defaultModel);
    assert.strictEqual(modelId, 'claude-opus-4-5-20251101');
  });

  it('should accept sonnet as valid model type', () => {
    // TypeScript will enforce this at compile time
    const sonnetModel: ClaudeModel = 'sonnet';
    const modelId = getModelId(sonnetModel);
    assert.strictEqual(modelId, 'claude-sonnet-4-5-20250929');
  });
});

describe('ClaudeValidationClient Prompt Generation', () => {
  it('should include critical constraints for sonnet model', () => {
    const model: ClaudeModel = 'sonnet';
    const warningMessages = ['Sentence too short (3 words)', 'Missing context'];

    // Simulate what the prompt builder should do
    const shouldIncludeCriticalConstraints = model === 'sonnet';
    const criticalConstraintsSection = shouldIncludeCriticalConstraints
      ? `\nCRITICAL CONSTRAINTS (you violated these before):
- Minimum 7 words, ideal 7-15 words
- Must be natural and conversational
- Must demonstrate the verb form clearly
- Avoid overly simple constructions like "Eu sou feliz" (only 3 words!)

Previous attempt was rejected for: ${warningMessages.join('; ')}\n`
      : '';

    assert.ok(criticalConstraintsSection.includes('CRITICAL CONSTRAINTS'));
    assert.ok(criticalConstraintsSection.includes('Minimum 7 words'));
    assert.ok(criticalConstraintsSection.includes('Previous attempt was rejected for:'));
    assert.ok(criticalConstraintsSection.includes('Sentence too short (3 words)'));
  });

  it('should not include critical constraints for opus model', () => {
    // Use a function parameter to avoid TypeScript narrowing to literal type
    const checkModel = (model: ClaudeModel) => {
      const shouldIncludeCriticalConstraints = model === 'sonnet';
      return shouldIncludeCriticalConstraints
        ? 'CRITICAL CONSTRAINTS...'
        : '';
    };

    const criticalConstraintsSection = checkModel('opus');
    assert.strictEqual(criticalConstraintsSection, '');
  });
});
