#!/usr/bin/env node
/**
 * Test script for Gemini authentication methods
 * 
 * Usage:
 *   node test-gemini-auth.ts              # Use ADC (OAuth)
 *   node test-gemini-auth.ts --api-key    # Use API key
 */

import { GeminiClient } from './lib/gemini-client.ts';
import type { IntermediateVerb } from './lib/types.ts';

async function main() {
  const useApiKey = process.argv.includes('--api-key');

  console.log('\n🧪 Testing Gemini Client Authentication\n');
  console.log(`Auth method: ${useApiKey ? 'API Key' : 'OAuth/ADC'}\n`);

  let client: GeminiClient;

  try {
    if (useApiKey) {
      const apiKey = process.env.GEMINI_API_KEY;
      if (!apiKey) {
        throw new Error('GEMINI_API_KEY environment variable not set');
      }
      client = new GeminiClient({
        apiKey,
        debug: true
      });
      console.log('✓ Client initialized with API key\n');
    } else {
      client = new GeminiClient({
        useAuth: true,
        debug: true
      });
      console.log('✓ Client initialized with OAuth/ADC\n');
      console.log('  Credentials from: gcloud auth application-default login\n');
    }

    // Simple test: validate a basic verb structure
    console.log('Testing API call with simple validation...\n');
    
    const testVerb: IntermediateVerb = {
      infinitive: 'ser',
      translation: 'to be',
      frequencyRank: 1,
      isIrregular: true,
      cefrLevel: 'A1' as const,
      conjugations: {
        presente: {
          eu: 'sou',
          voce_ele_ela: 'é',
          nos: 'somos',
          voces_eles_elas: 'são'
        },
        preteritoPerfeito: {
          eu: 'fui',
          voce_ele_ela: 'foi',
          nos: 'fomos',
          voces_eles_elas: 'foram'
        },
        preteritoImperfeito: {
          eu: 'era',
          voce_ele_ela: 'era',
          nos: 'éramos',
          voces_eles_elas: 'eram'
        },
        futuroDoPresente: {
          eu: 'serei',
          voce_ele_ela: 'será',
          nos: 'seremos',
          voces_eles_elas: 'serão'
        },
        futuroDoPreterito: {
          eu: 'seria',
          voce_ele_ela: 'seria',
          nos: 'seríamos',
          voces_eles_elas: 'seriam'
        },
        presenteDoSubjuntivo: {
          eu: 'seja',
          voce_ele_ela: 'seja',
          nos: 'sejamos',
          voces_eles_elas: 'sejam'
        },
        preteritoImperfeitoDoSubjuntivo: {
          eu: 'fosse',
          voce_ele_ela: 'fosse',
          nos: 'fôssemos',
          voces_eles_elas: 'fossem'
        },
        futuroDoSubjuntivo: {
          eu: 'for',
          voce_ele_ela: 'for',
          nos: 'formos',
          voces_eles_elas: 'forem'
        },
        imperativo: {
          eu: '-',
          voce_ele_ela: 'seja',
          nos: 'sejamos',
          voces_eles_elas: 'sejam'
        },
        gerundioParticipio: {
          eu: 'sendo/sido',
          voce_ele_ela: 'sendo/sido',
          nos: 'sendo/sido',
          voces_eles_elas: 'sendo/sido'
        }
      },
      sentenceTemplates: {}
    };

    const issues = await client.validateConjugations(testVerb);

    console.log('\n✅ API call successful!\n');
    console.log('Validation result:');
    if (issues.length === 0) {
      console.log('  ✓ No issues found - conjugations are valid!\n');
    } else {
      console.log(`  ⚠️  Found ${issues.length} issue(s):\n`);
      issues.forEach((issue, i) => {
        console.log(`  ${i + 1}. [${issue.severity}] ${issue.field}: ${issue.message}`);
      });
      console.log();
    }

    console.log('🎉 Authentication and API calls working correctly!\n');

  } catch (error) {
    console.error('\n❌ Test failed:\n');
    if (error instanceof Error) {
      console.error(`  ${error.message}\n`);
      
      if (!useApiKey && error.message.includes('access token')) {
        console.error('  💡 Setup instructions:');
        console.error('     1. Install gcloud CLI: brew install --cask google-cloud-sdk');
        console.error('     2. Run: gcloud auth application-default login');
        console.error('     3. Enable API: gcloud services enable generativelanguage.googleapis.com\n');
      } else if (useApiKey && error.message.includes('GEMINI_API_KEY')) {
        console.error('  💡 Set your API key:');
        console.error('     export GEMINI_API_KEY="your-api-key-here"\n');
      }
    } else {
      console.error(error);
    }
    process.exit(1);
  }
}

main();
