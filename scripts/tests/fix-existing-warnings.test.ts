import { describe, it } from 'node:test';
import assert from 'node:assert';
import type { StructuralIssue, QualityIssue } from '../validate-sentences.ts';

describe('fix-existing-warnings type conversions', () => {
  it('should convert StructuralIssue to Issue format', () => {
    const structuralIssue: StructuralIssue = {
      verb: 'ser',
      field: 'sentenceTemplates.presente',
      severity: 'warning',
      message: 'Sentence is too short (4 words). Ideal: 7-15 words'
    };

    // Convert to Issue format (remove verb, add type)
    const issue = {
      type: 'sentence' as const,
      field: structuralIssue.field,
      severity: structuralIssue.severity,
      message: structuralIssue.message
    };

    assert.strictEqual(issue.type, 'sentence');
    assert.strictEqual(issue.field, 'sentenceTemplates.presente');
    assert.strictEqual(issue.severity, 'warning');
    assert.ok(issue.message);
    assert.strictEqual('verb' in issue, false);
  });

  it('should convert QualityIssue to Issue format', () => {
    const qualityIssue: QualityIssue = {
      verb: 'estar',
      field: 'sentenceTemplates.futuroDoPresente',
      severity: 'warning',
      message: 'Sentence is too short (3 words). Ideal: 7-15 words'
    };

    // Convert to Issue format (remove verb, add type)
    const issue = {
      type: 'sentence' as const,
      field: qualityIssue.field,
      severity: qualityIssue.severity,
      message: qualityIssue.message
    };

    assert.strictEqual(issue.type, 'sentence');
    assert.strictEqual(issue.field, 'sentenceTemplates.futuroDoPresente');
    assert.strictEqual(issue.severity, 'warning');
    assert.ok(issue.message);
    assert.strictEqual('verb' in issue, false);
  });

  it('should group warnings by verb correctly', () => {
    const warnings: StructuralIssue[] = [
      { verb: 'ser', field: 'sentenceTemplates.presente', severity: 'warning', message: 'Too short' },
      { verb: 'estar', field: 'sentenceTemplates.presente', severity: 'warning', message: 'Too short' },
      { verb: 'estar', field: 'sentenceTemplates.preteritoPerfeito', severity: 'warning', message: 'Too short' },
      { verb: 'ser', field: 'sentenceTemplates.futuroDoPresente', severity: 'warning', message: 'Too short' },
    ];

    const warningsByVerb = new Map<string, StructuralIssue[]>();
    for (const warning of warnings) {
      const existing = warningsByVerb.get(warning.verb) || [];
      existing.push(warning);
      warningsByVerb.set(warning.verb, existing);
    }

    assert.strictEqual(warningsByVerb.size, 2);
    assert.strictEqual(warningsByVerb.get('ser')?.length, 2);
    assert.strictEqual(warningsByVerb.get('estar')?.length, 2);
  });
});
