#!/usr/bin/env node
/**
 * Sonnet Fix Warnings - One-Time Cleanup Script
 *
 * This script:
 * 1. Finds verbs with validation warnings (severity === 'warning')
 * 2. Uses Claude Sonnet to fix those warnings
 * 3. Writes fixes back to source files
 * 4. Re-integrates and validates to show before/after stats
 *
 * This is a ONE-TIME cleanup script to address the existing 142 warnings
 * in the dataset. Uses Sonnet instead of Opus for 80% cost savings.
 *
 * Usage:
 *   node fix-existing-warnings.ts              # Fix all warnings
 *   node fix-existing-warnings.ts --dry-run    # Preview what would be fixed
 */
import { readJSON } from './lib/file-utils.ts';
import { ClaudeValidationClient } from './lib/claude-validation-client.ts';
import { validateSentences } from './validate-sentences.ts';
import { integrateSentences } from './integrate-sentences.ts';
import type { IntermediateVerb, Issue } from './lib/types.ts';
import type { StructuralIssue, QualityIssue } from './validate-sentences.ts';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = dirname(__filename);
const INTERMEDIATE_VERBS_PATH = join(__dirname, '../Data/intermediate/intermediate-verbs-complete.json');

type ValidationIssue = StructuralIssue | QualityIssue;

async function fixExistingWarnings() {
  console.log('🔍 Warning Fix (Sonnet)\n');

  // Parse command line arguments
  const isDryRun = process.argv.includes('--dry-run');

  if (isDryRun) {
    console.log('🏃 DRY RUN MODE: No API calls will be made, no files will be changed\n');
  }

  // Check for API key (skip if dry run)
  let anthropicKey = '';
  let validationClient: ClaudeValidationClient | null = null;

  if (!isDryRun) {
    anthropicKey = process.env.ANTHROPIC_API_KEY || '';
    if (!anthropicKey) {
      throw new Error('ANTHROPIC_API_KEY not set in environment');
    }

    const debug = process.env.DEBUG === 'true';
    validationClient = new ClaudeValidationClient(anthropicKey, debug, 'sonnet');
  }

  // Load intermediate verbs
  const data = readJSON<{ verbs: IntermediateVerb[] }>(INTERMEDIATE_VERBS_PATH);
  console.log(`📖 Loaded ${data.verbs.length} verbs\n`);

  // Run structural validation to find warnings
  console.log('🔎 Running validation...');
  const initialReport = validateSentences(data.verbs);

  // Collect all warnings (both structural and quality)
  const allWarnings: ValidationIssue[] = [
    ...initialReport.structural.issues.filter(i => i.severity === 'warning'),
    ...initialReport.quality.issues.filter(i => i.severity === 'warning')
  ];

  // Group warnings by verb
  const warningsByVerb = new Map<string, ValidationIssue[]>();
  for (const warning of allWarnings) {
    const existing = warningsByVerb.get(warning.verb) || [];
    existing.push(warning);
    warningsByVerb.set(warning.verb, existing);
  }

  const verbsWithWarnings = Array.from(warningsByVerb.keys());
  const totalWarnings = allWarnings.length;

  console.log(`   Found ${verbsWithWarnings.length} verbs with ${totalWarnings} warnings\n`);

  if (verbsWithWarnings.length === 0) {
    console.log('✅ No warnings found, nothing to fix\n');
    return {
      allFixed: true,
      stats: {
        total: 0,
        processed: 0,
        fixed: 0,
        failed: 0,
        warningsBefore: 0,
        warningsAfter: 0
      }
    };
  }

  // DRY RUN: Show what would be processed
  if (isDryRun) {
    console.log('📋 VERBS THAT WOULD BE PROCESSED:\n');

    let shown = 0;
    const maxShow = 10;

    for (const [verbName, warnings] of warningsByVerb.entries()) {
      if (shown >= maxShow) {
        console.log(`\n... and ${verbsWithWarnings.length - maxShow} more verbs\n`);
        break;
      }

      console.log(`[${shown + 1}/${verbsWithWarnings.length}] ${verbName}`);
      console.log(`  ⚠️  ${warnings.length} warnings:`);

      // Show first 3 warnings
      for (const warning of warnings.slice(0, 3)) {
        console.log(`     - [${warning.field}] ${warning.message}`);
      }
      if (warnings.length > 3) {
        console.log(`     ... and ${warnings.length - 3} more`);
      }
      console.log();

      shown++;
    }

    console.log('💡 Run without --dry-run to fix these warnings\n');
    return {
      allFixed: true,
      stats: {
        total: verbsWithWarnings.length,
        processed: 0,
        fixed: 0,
        failed: 0,
        warningsBefore: totalWarnings,
        warningsAfter: totalWarnings
      }
    };
  }

  // REAL RUN: Process verbs in batches
  console.log(`🤖 Fixing warnings with Claude Sonnet (batched)...\n`);

  const BATCH_SIZE = 10;
  let processed = 0;
  let fixed = 0;
  const failedVerbs: string[] = [];

  // Group verbs into batches
  const batches: string[][] = [];
  for (let i = 0; i < verbsWithWarnings.length; i += BATCH_SIZE) {
    batches.push(verbsWithWarnings.slice(i, i + BATCH_SIZE));
  }

  console.log(`Processing ${verbsWithWarnings.length} verbs in ${batches.length} batches of up to ${BATCH_SIZE} verbs\n`);

  for (let batchIndex = 0; batchIndex < batches.length; batchIndex++) {
    const batch = batches[batchIndex];
    console.log(`📦 Batch ${batchIndex + 1}/${batches.length} (${batch.join(', ')})...`);

    // Collect verb objects and issues for this batch
    const batchVerbs: IntermediateVerb[] = [];
    const issuesMap = new Map<string, Issue[]>();

    for (const verbName of batch) {
      const verb = data.verbs.find(v => v.infinitive === verbName);
      if (!verb) {
        console.log(`  ❌ ${verbName}: Verb not found in dataset`);
        failedVerbs.push(verbName);
        processed++;
        continue;
      }

      const warnings = warningsByVerb.get(verbName) || [];

      // Convert warnings to Issue format
      const issues: Issue[] = warnings.map(w => ({
        type: 'sentence' as const,
        field: w.field,
        severity: w.severity,
        message: w.message
      }));

      batchVerbs.push(verb);
      issuesMap.set(verbName, issues);
    }

    if (batchVerbs.length === 0) {
      console.log(`  ⚠️  No valid verbs in batch, skipping\n`);
      continue;
    }

    // Try batch processing first
    try {
      if (!validationClient) {
        throw new Error('Validation client not initialized');
      }

      console.log(`  🔧 Processing batch of ${batchVerbs.length} verbs...`);
      const updateCounts = await validationClient.regenerateSentencesBatch(batchVerbs, issuesMap);

      // Report results for each verb in batch
      for (const verb of batchVerbs) {
        processed++;
        const count = updateCounts.get(verb.infinitive) || 0;
        const warnings = warningsByVerb.get(verb.infinitive) || [];

        console.log(`  [${processed}/${verbsWithWarnings.length}] ${verb.infinitive}: ${count} sentences updated (${warnings.length} warnings)`);

        if (count > 0) {
          fixed++;
        } else {
          failedVerbs.push(verb.infinitive);
        }
      }
    } catch (error) {
      // Batch failed - fall back to individual processing
      console.log(`  ⚠️  Batch processing failed: ${error instanceof Error ? error.message : String(error)}`);
      console.log(`  🔄 Falling back to individual processing for this batch...\n`);

      for (const verb of batchVerbs) {
        processed++;
        const verbName = verb.infinitive;
        const warnings = warningsByVerb.get(verbName) || [];

        console.log(`  [${processed}/${verbsWithWarnings.length}] ${verbName}...`);
        console.log(`    ⚠️  Found ${warnings.length} warnings`);

        try {
          const issues = issuesMap.get(verbName) || [];
          const updatedCount = await validationClient!.regenerateSentencesToSourceFiles(verb, issues);
          console.log(`    ✅ Fixed and wrote ${updatedCount} sentences to source files`);
          fixed++;
        } catch (individualError) {
          console.log(`    ❌ Fix failed: ${individualError instanceof Error ? individualError.message : String(individualError)}`);
          failedVerbs.push(verbName);
        }

        // Rate limit between individual retries
        if (processed < verbsWithWarnings.length) {
          await new Promise(resolve => setTimeout(resolve, 1000));
        }
      }
    }

    console.log(''); // Blank line after batch

    // Rate limiting: wait 1 second between batches
    if (batchIndex < batches.length - 1) {
      await new Promise(resolve => setTimeout(resolve, 1000));
    }
  }

  // Re-integrate sentences to sync fixes into intermediate file
  console.log('\n🔄 Re-integrating fixed sentences...');
  await integrateSentences();

  // Re-validate to get final warning count
  console.log('\n🔎 Running final validation...');
  const reloadedData = readJSON<{ verbs: IntermediateVerb[] }>(INTERMEDIATE_VERBS_PATH);
  const finalReport = validateSentences(reloadedData.verbs);

  const finalWarnings = finalReport.structural.warningCount + finalReport.quality.warningCount;

  // Summary
  console.log('\n📊 SUMMARY');
  console.log(`Total verbs processed: ${processed}`);
  console.log(`Total warnings fixed: ${totalWarnings - finalWarnings}`);
  console.log(`Failed: ${failedVerbs.length}`);

  if (failedVerbs.length > 0) {
    console.log('\nFailed verbs:');
    for (const verbName of failedVerbs) {
      console.log(`  - ${verbName}`);
    }
  }

  console.log();

  const allFixed = failedVerbs.length === 0;

  return {
    allFixed,
    stats: {
      total: verbsWithWarnings.length,
      processed,
      fixed,
      failed: failedVerbs.length,
      warningsBefore: totalWarnings,
      warningsAfter: finalWarnings
    }
  };
}

// Export for use in other scripts
export { fixExistingWarnings };

// Run if executed directly
if (import.meta.url === `file://${process.argv[1]}`) {
  fixExistingWarnings()
    .then(result => {
      process.exit(result.allFixed ? 0 : 1);
    })
    .catch(error => {
      console.error('❌ Error:', error instanceof Error ? error.message : String(error));
      process.exit(1);
    });
}
