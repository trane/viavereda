/**
 * normalize-portuguese.ts
 *
 * Normalizes Portuguese words for dictionary lookup by handling:
 * - Feminine → masculine forms (grosseira → grosseiro)
 * - Plural → singular forms (rédeas → rédea)
 * - Diminutives → base forms (trenzinho → trem)
 * - Augmentatives → base forms (casarão → casa)
 * - Common spelling variants (karatê → caratê)
 */

export interface NormalizationResult {
  original: string;
  normalized: string[];
  transformations: string[];
}

/**
 * Common diminutive suffixes in Portuguese
 * Order matters - longer suffixes first to avoid partial matches
 */
const DIMINUTIVE_SUFFIXES = [
  // -inho/-inha variants
  { suffix: "zinhos", replacement: "s" }, // cãezinhos → cães
  { suffix: "zinhas", replacement: "s" },
  { suffix: "zinho", replacement: "" }, // cãozinho → cão
  { suffix: "zinha", replacement: "" },
  { suffix: "inhos", replacement: "s" }, // carrinhos → carros
  { suffix: "inhas", replacement: "s" },
  { suffix: "inho", replacement: "o" }, // carrinho → carro, but trenzinho → trem
  { suffix: "inha", replacement: "a" }, // bonequinha → boneca

  // -ito/-ita (less common in Brazilian Portuguese)
  { suffix: "itos", replacement: "s" },
  { suffix: "itas", replacement: "s" },
  { suffix: "ito", replacement: "o" },
  { suffix: "ita", replacement: "a" },
];

/**
 * Common augmentative suffixes
 */
const AUGMENTATIVE_SUFFIXES = [
  { suffix: "ões", replacement: "ões" }, // keep as-is, often valid words
  { suffix: "ão", replacement: "a" }, // casarão → casa (sometimes)
  { suffix: "ona", replacement: "a" },
  { suffix: "aço", replacement: "o" },
  { suffix: "aça", replacement: "a" },
];

/**
 * Spelling variants mapping
 */
const SPELLING_VARIANTS: Record<string, string[]> = {
  // k → c variants
  karatê: ["caratê", "karate"],
  karate: ["caratê", "karatê"],
  ketchup: ["catchup"],

  // Foreign plurals
  hashis: ["hashi"],

  // Accent variants (both directions)
  bebê: ["bebe"],
  você: ["voce"],
  necessaire: ["nécessaire"],
  cafe: ["café"],
  voce: ["você"],
  bebe: ["bebê"],
};

/**
 * Words that look like diminutives but aren't
 */
const FALSE_DIMINUTIVES = new Set([
  "caminho", // path (not camo + inho)
  "ninho", // nest
  "inho", // itself
  "vinho", // wine
  "moinho", // mill
  "linho", // linen
  "espinho", // thorn
  "carinho", // affection
  "vizinho", // neighbor
  "padrinho", // godfather
  "madrinha", // godmother
  "rainha", // queen
  "galinha", // chicken
  "farinha", // flour
  "cozinha", // kitchen
  "marinha", // navy
  "sardinha", // sardine
  "ladainha", // litany
  "campanha", // campaign
  "montanha", // mountain
  "tamanho", // size
  "estranho", // strange
  "banho", // bath
  "ganho", // gain
  "sonho", // dream
  "junho", // June
  "julho", // July
]);

/**
 * Irregular diminutive mappings (diminutive → base)
 * Note: some diminutives can map to multiple bases (bonequinha → boneca, boneco)
 */
const IRREGULAR_DIMINUTIVES: Record<string, string[]> = {
  trenzinho: ["trem"],
  pãozinho: ["pão"],
  cãozinho: ["cão"],
  mãozinha: ["mão"],
  florzinha: ["flor"],
  mulherzinha: ["mulher"],
  colherzinha: ["colher"],
  papelzinho: ["papel"],
  anzolzinho: ["anzol"],
  farolzinho: ["farol"],
  bonequinha: ["boneca", "boneco"], // dictionary has boneco with both genders
  bonequinho: ["boneco"],
  caminhãozinho: ["caminhão"],
  aviãozinho: ["avião"],
  balãozinho: ["balão"],
  coraçãozinho: ["coração"],
  patinho: ["pato"],
  gatinho: ["gato"],
  cachorrinho: ["cachorro"],
  passarinho: ["pássaro"],
  livrinho: ["livro"],
  carrinho: ["carro"],
  baldinho: ["balde"],
  pazinha: ["pá"],
  barriguinha: ["barriga"],
  bichinho: ["bicho"],
  cavalinho: ["cavalo"],
};

/**
 * Common verb conjugation patterns to infinitive
 * Maps conjugated forms back to infinitive for dictionary lookup
 */
const VERB_CONJUGATION_PATTERNS = [
  // 3rd person singular preterite (-ar verbs): -ou → -ar
  { suffix: "ou", replacement: "ar", minStem: 2 },
  // 3rd person singular preterite (-er/-ir verbs): -eu/-iu → -er/-ir
  { suffix: "eu", replacement: "er", minStem: 2 },
  { suffix: "iu", replacement: "ir", minStem: 2 },
  // Past participle (-ado/-ido): try infinitive
  { suffix: "ado", replacement: "ar", minStem: 2 },
  { suffix: "ido", replacement: "ir", minStem: 2 },
  { suffix: "ida", replacement: "ir", minStem: 2 },
  { suffix: "ada", replacement: "ar", minStem: 2 },
  // 3rd person plural present: -am → -ar, -em → -er, -em → -ir
  { suffix: "am", replacement: "ar", minStem: 2 },
  { suffix: "em", replacement: "er", minStem: 2 },
  // Irregular preterite patterns
  { suffix: "uziu", replacement: "uzir", minStem: 2 }, // conduziu → conduzir
  { suffix: "uiu", replacement: "uir", minStem: 2 }, // ruiu → ruir, incluiu → incluir
];

/**
 * Normalize a Portuguese word for dictionary lookup
 * Returns multiple candidate forms to try
 */
export function normalizeWord(word: string): NormalizationResult {
  const original = word.trim();
  const lower = original.toLowerCase();
  const candidates: Set<string> = new Set();
  const transformations: string[] = [];

  // Always include the original (lowercase)
  candidates.add(lower);

  // Check spelling variants first
  if (SPELLING_VARIANTS[lower]) {
    for (const variant of SPELLING_VARIANTS[lower]) {
      candidates.add(variant);
      transformations.push(`spelling: ${lower} → ${variant}`);
    }
  }

  // Check irregular diminutives
  if (IRREGULAR_DIMINUTIVES[lower]) {
    for (const base of IRREGULAR_DIMINUTIVES[lower]) {
      candidates.add(base);
      transformations.push(`irregular diminutive: ${lower} → ${base}`);
    }
  }

  // Skip false diminutives
  if (!FALSE_DIMINUTIVES.has(lower)) {
    // Try diminutive removal
    for (const { suffix, replacement } of DIMINUTIVE_SUFFIXES) {
      if (lower.endsWith(suffix)) {
        const stem = lower.slice(0, -suffix.length);
        if (stem.length >= 2) {
          const base = stem + replacement;
          candidates.add(base);
          transformations.push(`diminutive: ${lower} → ${base}`);

          // Special case: -inho where the base doesn't end in 'o'
          // e.g., trenzinho → trem (not treno)
          if (suffix === "inho" && !isValidPortugueseEnding(base)) {
            const altBase = stem;
            candidates.add(altBase);
            transformations.push(`diminutive (alt): ${lower} → ${altBase}`);
          }
        }
        break; // Only apply first matching suffix
      }
    }
  }

  // Try plural → singular
  const singularForms = toSingular(lower);
  for (const singular of singularForms) {
    if (singular !== lower) {
      candidates.add(singular);
      transformations.push(`plural: ${lower} → ${singular}`);
    }
  }

  // Try feminine → masculine (for adjectives)
  const masculineForms = toMasculine(lower);
  for (const masculine of masculineForms) {
    if (masculine !== lower) {
      candidates.add(masculine);
      transformations.push(`feminine: ${lower} → ${masculine}`);
    }
  }

  // Try verb conjugation → infinitive
  const infinitiveForms = toInfinitive(lower);
  for (const infinitive of infinitiveForms) {
    if (infinitive !== lower) {
      candidates.add(infinitive);
      transformations.push(`verb: ${lower} → ${infinitive}`);
    }
  }

  // Remove duplicates and return
  return {
    original,
    normalized: Array.from(candidates),
    transformations,
  };
}

/**
 * Convert plural forms to singular
 */
function toSingular(word: string): string[] {
  const results: string[] = [];

  // -ões → -ão (leões → leão)
  if (word.endsWith("ões")) {
    results.push(word.slice(0, -3) + "ão");
  }

  // -ães → -ão (pães → pão, cães → cão)
  if (word.endsWith("ães")) {
    results.push(word.slice(0, -3) + "ão");
  }

  // -ais → -al (animais → animal)
  if (word.endsWith("ais")) {
    results.push(word.slice(0, -2) + "l");
  }

  // -éis → -el (papéis → papel)
  if (word.endsWith("éis")) {
    results.push(word.slice(0, -3) + "el");
  }

  // -is → -il (barris → barril) or -is → -l (fáceis → fácil)
  if (word.endsWith("is") && !word.endsWith("ais") && !word.endsWith("éis")) {
    results.push(word.slice(0, -2) + "il");
    results.push(word.slice(0, -2) + "l");
  }

  // -es → -e or remove (after consonant)
  if (word.endsWith("es")) {
    const stem = word.slice(0, -2);
    // Check if stem ends in consonant that typically takes -es plural
    if (/[rsz]$/.test(stem)) {
      results.push(stem);
    }
    results.push(word.slice(0, -1)); // just remove 's'
  }

  // Simple -s removal (most common)
  if (word.endsWith("s") && word.length > 2) {
    results.push(word.slice(0, -1));
  }

  return results;
}

/**
 * Convert feminine forms to masculine (for adjectives)
 */
function toMasculine(word: string): string[] {
  const results: string[] = [];

  // -a → -o (bonita → bonito, rápida → rápido)
  if (word.endsWith("a")) {
    results.push(word.slice(0, -1) + "o");
  }

  // -eira → -eiro (grosseira → grosseiro)
  if (word.endsWith("eira")) {
    results.push(word.slice(0, -4) + "eiro");
  }

  // -ora → -or (professora → professor)
  if (word.endsWith("ora")) {
    results.push(word.slice(0, -1)); // Remove 'a'
  }

  // -ã → -ão (alemã → alemão)
  if (word.endsWith("ã")) {
    results.push(word.slice(0, -1) + "ão");
  }

  // -ona → -ão (valentona → valentão)
  if (word.endsWith("ona")) {
    results.push(word.slice(0, -3) + "ão");
  }

  return results;
}

/**
 * Convert verb conjugations to infinitive
 */
function toInfinitive(word: string): string[] {
  const results: string[] = [];

  for (const pattern of VERB_CONJUGATION_PATTERNS) {
    if (word.endsWith(pattern.suffix)) {
      const stem = word.slice(0, -pattern.suffix.length);
      if (stem.length >= pattern.minStem) {
        results.push(stem + pattern.replacement);
      }
    }
  }

  return results;
}

/**
 * Check if a word has a valid Portuguese ending
 * Used to detect when diminutive removal produces invalid forms
 */
function isValidPortugueseEnding(word: string): boolean {
  // Most Portuguese words end in vowels or common consonants
  return /[aeiouãõrlnsz]$/i.test(word);
}

/**
 * Batch normalize multiple words
 */
export function normalizeWords(words: string[]): Map<string, NormalizationResult> {
  const results = new Map<string, NormalizationResult>();
  for (const word of words) {
    results.set(word, normalizeWord(word));
  }
  return results;
}

/**
 * Get all normalized candidates for a word, ordered by likelihood
 */
export function getNormalizedCandidates(word: string): string[] {
  const result = normalizeWord(word);
  // Original form first, then transformations
  const candidates = [result.original.toLowerCase()];
  for (const norm of result.normalized) {
    if (!candidates.includes(norm)) {
      candidates.push(norm);
    }
  }
  return candidates;
}
