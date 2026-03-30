#!/usr/bin/env node
// scripts/run-pipeline.ts
/**
 * Via Vereda Verb Dataset Pipeline
 *
 * Complete end-to-end pipeline for generating Portuguese verb data:
 *
 * BOOTSTRAP (automatic, runs if data missing):
 *   - Fetch verb list CSV (cached)
 *   - Cache HTML pages from conjugacao.com.br (incremental)
 *
 * DATASET PROCESSING:
 *   1. Validate source data - Check conjugations, lemmas, tenses
 *   2. Generate compound tenses - Create compound tenses from simple forms
 *   3. Compute CEFR levels - Calculate difficulty levels for all verb forms
 *   4. Generate sentences - Create practice sentences using Sonnet
 *   5. Integrate sentences - Load sentence files into intermediate verbs
 *   6. Validate sentences - Check sentence quality and structure
 *
 * OPTIONAL QUALITY PASS (--opus-validation flag):
 *   7. Opus validation - High-quality error checking with Opus
 *   8. Apply fixes - Update source files with corrections
 *   9. Re-integrate - Sync fixes back to intermediate file
 *   10. Final validation - Confirm fixes worked
 *
 * APP DATA GENERATION:
 *   11. Build app-data.json - Generate final production data file
 *
 * Usage:
 *   cd scripts && node run-pipeline.ts                     # Fast mode (Sonnet only)
 *   cd scripts && node run-pipeline.ts --opus-validation   # High quality (+ Opus)
 *   cd scripts && node run-pipeline.ts --force-refresh     # Re-fetch all cached data
 *   cd scripts && node run-pipeline.ts --local             # Use local LLM (LM Studio)
 *
 * Flags:
 *   --opus-validation  Enable expensive but thorough Opus validation
 *   --force-refresh    Re-download CSV and HTML cache (bootstrap only)
 *   --local            Use local LLM instead of Anthropic Claude
 *
 * Requirements:
 *   ANTHROPIC_API_KEY environment variable (for Anthropic mode & Opus)
 *   LM Studio running on localhost:1234 (for --local mode)
 */
import { spawn } from 'node:child_process';
import { existsSync } from 'node:fs';
import { join } from 'node:path';
import { validateSource } from './validate-source.ts';
import { generateCompounds } from './generate-compounds.ts';
import { computeCefr } from './compute-cefr.ts';
import { integrateSentences } from './integrate-sentences.ts';
import { opusValidateAndFix } from './validate-and-fix.ts';
import { assembleAppData } from './assemble-app-data.ts';
import { downloadFile } from './lib/file-utils.ts';
import { getCachedHTML, fetchRegenciaPages } from './lib/html-cache.ts';

const CSV_URL = 'https://raw.githubusercontent.com/Troyciv/PT_ConjugationTrainer_Anki/master/pt_1000verbs.csv';
const CSV_PATH = '../data/sources/pt_1000verbs.csv';

/**
 * Run a script as a subprocess
 */
async function runScript(scriptPath: string, scriptName: string, extraArgs: string[] = []): Promise<boolean> {
  return new Promise((resolve) => {
    const child = spawn('node', [scriptPath, ...extraArgs], {
      cwd: process.cwd(),
      stdio: 'inherit',
      env: process.env
    });

    child.on('close', (code) => {
      resolve(code === 0);
    });

    child.on('error', (error) => {
      console.error(`Error running ${scriptName}:`, error.message);
      resolve(false);
    });
  });
}

/**
 * Bootstrap: Ensure required data files are cached
 */
async function bootstrap(forceRefresh: boolean): Promise<void> {
  console.log('=== Bootstrap: Checking cached data ===\n');

  // Check CSV
  const csvExists = existsSync(CSV_PATH);
  if (!csvExists || forceRefresh) {
    const reason = forceRefresh ? '(forced refresh)' : '(not found)';
    console.log(`📥 Downloading verb list CSV ${reason}...`);
    await downloadFile(CSV_URL, CSV_PATH);
    console.log('✓ CSV downloaded\n');
  } else {
    console.log('✓ Verb list CSV cached\n');
  }

  // Fetch regência pages (reference data)
  await fetchRegenciaPages();

  // HTML cache is populated on-demand by other steps
  // Just verify the cache directory exists
  const cacheDir = join(process.cwd(), '../data/cache');
  if (!existsSync(cacheDir)) {
    console.log('📦 Creating HTML cache directory...\n');
  } else {
    console.log('✓ HTML cache ready\n');
  }
}

/**
 * Main pipeline orchestration
 */
async function runPipeline() {
  // Parse flags
  const useOpusValidation = process.argv.includes('--opus-validation');
  const forceRefresh = process.argv.includes('--force-refresh');
  const useLocalLLM = process.argv.includes('--local');

  console.log('╔════════════════════════════════════════════════════╗');
  console.log('║   Via Vereda Verb Dataset Pipeline                   ║');
  console.log('╚════════════════════════════════════════════════════╝\n');

  if (useOpusValidation) {
    console.log('🔥 OPUS VALIDATION ENABLED (high quality, more expensive)');
  } else {
    console.log('⚡ Fast mode (Sonnet only)');
  }
  if (forceRefresh) {
    console.log('🔄 Force refresh enabled (re-downloading cached data)');
  }
  if (useLocalLLM) {
    console.log('🏠 Using LOCAL LLM (LM Studio)');
  } else {
    console.log('☁️  Using Anthropic Claude API');
  }
  console.log();

  // BOOTSTRAP
  await bootstrap(forceRefresh);

  // DATASET PROCESSING
  console.log('=== Dataset Processing ===\n');

  // Step 1: Validate source data
  console.log('Step 1: Validating source data...');
  const validation = await validateSource();

  if (validation.errors.length > 0) {
    console.error('\n❌ Validation failed! Fix errors before continuing.');
    validation.errors.forEach(err => console.error(`  • ${err}`));
    process.exit(1);
  }

  if (validation.warnings.length > 0) {
    console.warn('\n⚠️  Validation warnings:');
    validation.warnings.forEach(warn => console.warn(`  • ${warn}`));
  }

  console.log('✓ Validation passed\n');

  // Step 2: Generate compound tenses
  console.log('Step 2: Generating compound tenses...');
  await generateCompounds();
  console.log('✓ Compound tenses generated\n');

  // Step 3: Compute CEFR levels
  console.log('Step 3: Computing CEFR levels...');
  await computeCefr();
  console.log('✓ CEFR levels computed\n');

  // Step 4: Generate sentences
  console.log('Step 4: Generating sentences...');
  const sentenceGenArgs = useLocalLLM ? ['--local'] : [];
  const sentenceGenSuccess = await runScript('./generate-sentences.ts', 'generate-sentences', sentenceGenArgs);

  if (!sentenceGenSuccess) {
    console.error('\n❌ Sentence generation failed!');
    process.exit(1);
  }
  console.log('✓ Sentences generated\n');

  // Step 5: Integrate sentences into intermediate verbs file
  console.log('Step 5: Integrating sentences...');
  await integrateSentences();
  console.log('✓ Sentences integrated\n');

  // Step 6: Validate sentences
  console.log('Step 6: Validating sentences...');
  const sentenceValidSuccess = await runScript('./validate-sentences.ts', 'validate-sentences');

  // Warn for validation issues, don't fail pipeline
  if (!sentenceValidSuccess) {
    console.warn('\n⚠️  Sentence validation found issues (see output above)');
    if (!useOpusValidation) {
      console.warn('Pipeline continuing despite validation issues.');
      console.warn('💡 Tip: Run with --opus-validation to automatically fix errors\n');
    }
  } else {
    console.log('✓ Sentences validated\n');
  }

  // OPTIONAL QUALITY PASS
  if (useOpusValidation && !sentenceValidSuccess) {
    const providerName = useLocalLLM ? 'Local LLM' : 'Cloud';
    console.log(`\n=== ${providerName} Quality Pass ===\n`);

    // Step 7: Validates and fixes errors
    console.log('Step 7: Validation and fixes...');
    const opusResult = await opusValidateAndFix({ useLocal: useLocalLLM });
    console.log(`✓ Processed ${opusResult.stats.validated} verbs\n`);

    if (opusResult.stats.fixed > 0) {
      // Step 8: Re-integrate updated source files
      console.log('Step 8: Re-integrating fixed sentences...');
      await integrateSentences();
      console.log('✓ Sentences re-integrated\n');

      // Step 9: Final validation
      console.log('Step 9: Final validation...');
      const finalValidSuccess = await runScript('./validate-sentences.ts', 'validate-sentences');

      if (!finalValidSuccess) {
        console.warn('\n⚠️  Some issues remain after Opus fixes');
        console.warn('Manual review may be needed.\n');
      } else {
        console.log('✓ Final validation passed!\n');
      }
    } else {
      console.log('ℹ️  No fixes were applied (all issues already resolved)\n');
    }
  }

  // APP DATA GENERATION
  console.log('\n=== App Data Generation ===\n');
  console.log('Step 10: Building app-data.json...');
  await assembleAppData();
  console.log('✓ App data generated\n');

  // COMPLETE
  console.log('╔════════════════════════════════════════════════════╗');
  console.log('║   ✅ Pipeline Complete!                            ║');
  console.log('╚════════════════════════════════════════════════════╝');
  console.log('\n📁 Output: Data/app-data.json');
}

runPipeline().catch(console.error);
