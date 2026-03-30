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
import { parseArgs } from 'node:util';
import { readJSON } from './lib/file-utils.ts';
import { ClaudeValidationClient } from './lib/claude-validation-client.ts';
import { validateSentences } from './validate-sentences.ts';
import type { IntermediateVerb } from './lib/types.ts';

interface ValidationOptions {
  useLocal?: boolean;
  validateAll?: boolean;
}

async function opusValidateAndFix(options?: ValidationOptions) {
  console.log('🔍 Validation & Fix\n');

  // Parse CLI arguments or use provided options
  let useLocal: boolean;
  let validateAll: boolean;

  if (options) {
    useLocal = options.useLocal ?? false;
    validateAll = options.validateAll ?? false;
  } else {
    const { values } = parseArgs({
      options: {
        local: { type: 'boolean', default: false },
        all: { type: 'boolean', default: false },
      },
      strict: true,
      allowPositionals: false,
    });

    useLocal = values.local ?? false;
    validateAll = values.all ?? false;
  }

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

  // Load intermediate verbs
  const data = readJSON<{ verbs: IntermediateVerb[] }>('../Data/intermediate/intermediate-verbs-complete.json');
  console.log(`📖 Loaded ${data.verbs.length} verbs\n`);

  // Run structural validation to find verbs with errors
  console.log('🔎 Running structural validation...');
  const structuralReport = validateSentences(data.verbs);

  // Find verbs with structural errors (skip warnings)
  const verbsWithErrors = new Set<string>();
  for (const issue of structuralReport.structural.issues) {
    if (issue.severity === 'error') {
      verbsWithErrors.add(issue.verb);
    }
  }

  console.log(`   Found ${verbsWithErrors.size} verbs with structural errors\n`);

  // Determine which verbs to validate
  let verbsToValidate: IntermediateVerb[];
  if (validateAll) {
    verbsToValidate = data.verbs;
    console.log('🔥 --all flag: Validating ALL verbs with Claude Opus (expensive!)\n');
  } else {
    verbsToValidate = data.verbs.filter(v => verbsWithErrors.has(v.infinitive));
  }

  if (verbsToValidate.length === 0) {
    console.log('✅ No verbs need Opus validation\n');
    return { allFixed: true, stats: { total: 0, validated: 0, fixed: 0, stillBroken: 0 } };
  }

  console.log(`🤖 Validating and fixing ${verbsToValidate.length} verbs with Claude Opus...\n`);

  // Validate and fix each verb
  let processed = 0;
  let hadIssues = 0;
  let fixed = 0;
  let stillBroken = 0;

  for (const verb of verbsToValidate) {
    processed++;
    console.log(`[${processed}/${verbsToValidate.length}] ${verb.infinitive}...`);

    try {
      // First, run structural validation to find obvious errors
      const structuralIssues = validateSentences([verb]).structural.issues
        .filter(i => i.severity === 'error');

      if (structuralIssues.length === 0) {
        console.log(`  ✅ No structural issues`);
        continue;
      }

      // Then validate with Claude Opus for deeper quality check
      const opusIssues = await validationClient.validateSentences(verb);

      // Convert StructuralIssue to Issue format before combining
      const convertedStructuralIssues: import('./lib/types.ts').Issue[] = structuralIssues.map(si => ({
        type: 'sentence' as const,
        field: si.field,
        severity: si.severity,
        message: si.message
      }));

      // Combine both types of issues
      const allIssues = [...convertedStructuralIssues, ...opusIssues];

      if (allIssues.length === 0) {
        console.log(`  ✅ No issues found`);
      } else {
        hadIssues++;
        console.log(`  ⚠️  Found ${allIssues.length} issues (${structuralIssues.length} structural, ${opusIssues.length} quality)`);

        // Show first 2 issues
        for (const issue of allIssues.slice(0, 2)) {
          console.log(`     - [${issue.field}] ${issue.message}`);
        }
        if (allIssues.length > 2) {
          console.log(`     ... and ${allIssues.length - 2} more`);
        }

        // Try to fix (single attempt, no retries)
        console.log(`  🔧 Attempting fix with Opus...`);
        try {
          const updatedCount = await validationClient.regenerateSentencesToSourceFiles(verb, allIssues);
          console.log(`  ✅ Fixed and wrote ${updatedCount} sentences to source files`);
          fixed++;
        } catch (error) {
          console.log(`  ❌ Fix failed: ${error instanceof Error ? error.message : String(error)}`);
          console.log(`     → Manual review needed`);
          stillBroken++;
        }
      }

      // Rate limiting: wait 1 second between requests
      if (processed < verbsToValidate.length) {
        await new Promise(resolve => setTimeout(resolve, 1000));
      }

    } catch (error) {
      console.log(`  ❌ Validation failed: ${error instanceof Error ? error.message : String(error)}`);
      stillBroken++;
    }
  }

  // Summary
  console.log('\n' + '='.repeat(60));
  console.log('📊 OPUS VALIDATION SUMMARY');
  console.log('='.repeat(60));
  console.log(`Total verbs processed: ${processed}`);
  console.log(`Verbs with issues found: ${hadIssues}`);
  console.log(`Verbs successfully fixed: ${fixed}`);
  console.log(`Verbs still broken: ${stillBroken}`);
  console.log('='.repeat(60) + '\n');

  const allFixed = stillBroken === 0;

  if (allFixed) {
    console.log('✅ All issues fixed!\n');
  } else {
    console.log(`⚠️  ${stillBroken} verbs still have issues requiring manual review\n`);
  }

  return {
    allFixed,
    stats: {
      total: processed,
      validated: processed,
      fixed,
      stillBroken
    }
  };
}

// Export for use in pipeline
export { opusValidateAndFix };

// Run if executed directly
if (import.meta.url === `file://${process.argv[1]}`) {
  opusValidateAndFix()
    .then(result => {
      process.exit(result.allFixed ? 0 : 1);
    })
    .catch(error => {
      console.error('❌ Error:', error instanceof Error ? error.message : String(error));
      process.exit(1);
    });
}
