import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import crypto from 'node:crypto';
import { readJSON, writeJSONAtomic } from './file-utils.ts';
import type { ValidationState, IntermediateVerb } from './types.ts';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const VALIDATION_STATE_PATH = path.resolve(__dirname, '../../Data/intermediate/validation-state.json');

export function loadValidationState(): ValidationState {
  if (!fs.existsSync(VALIDATION_STATE_PATH)) {
    return {
      lastRun: new Date().toISOString(),
      verbs: {},
    };
  }

  try {
    const state = readJSON<ValidationState>(VALIDATION_STATE_PATH);

    if (!state || typeof state.verbs !== 'object') {
      console.log('⚠️  Validation state corrupted, starting fresh');
      return {
        lastRun: new Date().toISOString(),
        verbs: {},
      };
    }

    return state;
  } catch (error) {
    console.log('⚠️  Validation state corrupted, starting fresh');
    return {
      lastRun: new Date().toISOString(),
      verbs: {},
    };
  }
}

export function saveValidationState(state: ValidationState): void {
  state.lastRun = new Date().toISOString();
  writeJSONAtomic(VALIDATION_STATE_PATH, state);
}

export function computeConjugationsHash(verb: IntermediateVerb): string {
  const hashInput = {
    infinitive: verb.infinitive,
    isIrregular: verb.isIrregular,
    isReflexive: verb.isReflexive,
    conjugations: verb.conjugations,
  };
  return crypto.createHash('sha256')
    .update(JSON.stringify(hashInput, Object.keys(hashInput).sort()))
    .digest('hex');
}

export function computeSentencesHash(verb: IntermediateVerb): string {
  const hashInput = {
    infinitive: verb.infinitive,
    cefrLevel: verb.cefrLevel,
    isReflexive: verb.isReflexive,
    sentenceTemplates: verb.sentenceTemplates,
  };
  // JSON.stringify preserves object property order in modern Node.js
  return crypto.createHash('sha256')
    .update(JSON.stringify(hashInput))
    .digest('hex');
}

export function needsProcessing(
  verb: IntermediateVerb,
  validationState: ValidationState,
  component: 'conjugations' | 'sentences'
): boolean {
  const componentData = component === 'conjugations'
    ? verb.conjugations
    : verb.sentenceTemplates;

  if (!componentData) return true;

  const state = validationState.verbs[verb.infinitive]?.[component];
  if (!state) return true;

  // Skip verbs flagged for manual review UNLESS the data has changed
  if (state.needsManualReview) {
    const currentHash = component === 'conjugations'
      ? computeConjugationsHash(verb)
      : computeSentencesHash(verb);

    // Only reprocess if the data changed (someone manually edited it)
    return currentHash !== state.hash;
  }

  // For verbs not flagged, check if data changed
  const currentHash = component === 'conjugations'
    ? computeConjugationsHash(verb)
    : computeSentencesHash(verb);

  return currentHash !== state.hash;
}
