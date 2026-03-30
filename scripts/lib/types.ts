export interface IntermediateVerb {
  infinitive: string;
  translation: string;
  frequencyRank: number;
  isIrregular: boolean;
  isReflexive?: boolean;
  cefrLevel?: string;
  conjugations: {
    [tense: string]: {
      [person: string]: string;
    };
  };
  sentenceTemplates?: {
    [tense: string]: string;
  };
  missingData?: string[];
}

export interface Config {
  sources: {
    ptConjugationTrainer: string;
    existingVerbs: string;
  };
  targetVerbCount: number;
  cefrDistribution: {
    a1: number;
    a2: number;
    b1: number;
    b2: number;
    c1: number;
    c2: number;
  };
  reflexiveVerbs: string[];
}

export interface ValidationResult {
  passed: boolean;
  errors: string[];
  warnings: string[];
}

export interface Issue {
  type: 'conjugation' | 'sentence' | 'metadata';
  field: string;
  severity: 'error' | 'warning';
  message: string;
}

export interface ComponentValidationState {
  hash: string;
  lastValidated: string;
  issues: Issue[];
  needsManualReview: boolean;
  fixAttempts: number;
  lastFixAttempt?: string;
  previousHash?: string;
}

export interface ValidationState {
  lastRun: string;
  verbs: {
    [verbId: string]: {
      conjugations?: ComponentValidationState;
      sentences?: ComponentValidationState;
      metadata?: ComponentValidationState;
    };
  };
}
