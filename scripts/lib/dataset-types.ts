// scripts/lib/dataset-types.ts

/** CEFR levels from A1 (beginner) to C2 (mastery) */
export type CefrLevel = "A1" | "A2" | "B1" | "B2" | "C1" | "C2";

/** Person codes for Brazilian Portuguese (4 persons, excluding tu/vós) */
export type PersonCode = "1s" | "3s" | "1p" | "3p";

/** Transitivity classifications */
export type Transitivity = "transitive" | "intransitive" | "linking" | "reflexive";

/** Gender/number agreement keys */
export type AgreementKey = "ms" | "fs" | "mp" | "fp";

/** Tense base level definition */
export interface Tense {
  id: string;
  name: string;
  baseCefrLevel: CefrLevel;
  /** Which persons are valid for this tense (e.g., imperativo has no 1s) */
  validPersons: PersonCode[];
}

/** Lemma metadata */
export interface Lemma {
  id: string;
  frequencyRank: number;
  transitivity: Transitivity;
  regencia: string[]; // Prepositions or "—" for none
}

/** Person-indexed conjugation forms (string or null for defective) */
export type PersonForms = {
  [K in PersonCode]: string | null;
};

/** Tense-indexed conjugations */
export type TenseConjugations = {
  [tenseId: string]: PersonForms;
};

/** Participle (simple string or double participle object) */
export type Participle = string | { regular: string; irregular: string };

/** Conjugation data for a single lemma */
export interface Conjugation {
  lemma: string;
  tenses: TenseConjugations;
  participle: Participle;
}

/** Form blank in sentence template */
export interface FormBlank {
  position: number;
  type: "form";
  valid: Array<{ lemma: string; tense: string }>;
}

/** Vocabulary blank in sentence template (future enhancement) */
export interface VocabBlank {
  position: number;
  type: "vocab";
  valid: string[];
}

/** Sentence blank (form or vocab) */
export type Blank = FormBlank | VocabBlank;

/** Slot variants for gender/number agreement */
export type SlotVariants = {
  [slotName: string]: {
    [K in AgreementKey]: string;
  };
};

/** Sentence template with typed blanks */
export interface Sentence {
  id: string;
  template: string;
  blanks: Blank[];
  slots?: SlotVariants;
  demonstratesRegencia?: string;
  vocabLevel: CefrLevel;
  /** Scene-setting context for the sentence (e.g., "No restaurante") */
  sceneSetting?: string;
  /** Natural English translation of the sentence */
  translationNatural?: string;
  metadata?: {
    generatedFrom?: string;
    originalTense?: string;
    lemma?: string;
    english?: string;
    [key: string]: any;
  };
}

/** Expanded conjugations with compound tenses */
export interface ExpandedConjugation {
  lemma: string;
  simple: TenseConjugations;
  compound: TenseConjugations;
  participle: Participle;
}

/** Individual form with computed CEFR level */
export interface Form {
  tense: string;
  person: PersonCode;
  form: string;
  cefrLevel: CefrLevel;
}

/** Forms dataset (lemma × tense × person) */
export interface FormsData {
  lemma: string;
  forms: Form[];
}
