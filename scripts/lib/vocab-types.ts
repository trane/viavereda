// scripts/lib/vocab-types.ts

import type { CefrLevel } from "./dataset-types.ts";

/** Part of speech for vocabulary items */
export type PartOfSpeech =
  | "noun"
  | "adjective"
  | "adverb"
  | "pronoun"
  | "preposition"
  | "conjunction"
  | "interjection";

/** Grammatical gender for Portuguese nouns */
export type Gender = "masculine" | "feminine";

/**
 * Raw vocabulary entry from CSV (one row per translation).
 * Multiple rows may share the same (portuguese, gender) pair when a word has multiple English meanings.
 */
export interface VocabEntry {
  /** Portuguese word (base form) */
  portuguese: string;
  /** Grammatical gender (masculine/feminine) */
  gender: Gender;
  /** English translation/meaning */
  english: string;
  /** CEFR level of this vocabulary item */
  cefr: CefrLevel;
  /** Part of speech */
  pos: PartOfSpeech;
}

/**
 * Vocabulary card representing a single Portuguese word with all its meanings.
 * Multiple CSV rows are grouped into one card by (portuguese, gender) pair.
 */
export interface VocabCard {
  /** Unique identifier: lowercase portuguese word + gender abbreviation (e.g., "casa-f", "livro-m") */
  id: string;
  /** Portuguese word (base form) */
  portuguese: string;
  /** Grammatical gender */
  gender: Gender;
  /** All English translations/meanings for this word */
  meanings: string[];
  /** CEFR level (takes the first encountered level for grouped entries) */
  cefr: CefrLevel;
  /** Part of speech */
  pos: PartOfSpeech;
}

/** Required headers in the vocabulary CSV file */
export const REQUIRED_VOCAB_HEADERS = ["portuguese", "gender", "english", "cefr", "pos"] as const;

/** Valid gender values in CSV (mapped to Gender type) */
export const GENDER_MAP: Record<string, Gender> = {
  m: "masculine",
  f: "feminine",
  masculine: "masculine",
  feminine: "feminine",
};

/** Valid part of speech values */
export const VALID_POS: PartOfSpeech[] = [
  "noun",
  "adjective",
  "adverb",
  "pronoun",
  "preposition",
  "conjunction",
  "interjection",
];

/** Valid CEFR levels */
export const VALID_CEFR: CefrLevel[] = ["A1", "A2", "B1", "B2", "C1", "C2"];
