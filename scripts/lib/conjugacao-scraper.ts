import type { IntermediateVerb } from "./types.ts";

// Map of tu/vós forms to você/vocês forms for Brazilian Portuguese
const PERSON_MAPPING = {
  tu: "voce_ele_ela", // Not used in BR, but keep for reference
  você: "voce_ele_ela",
  "ele/ela": "voce_ele_ela",
  nós: "nos",
  vós: "voces_eles_elas", // Not used in BR
  vocês: "voces_eles_elas",
  "eles/elas": "voces_eles_elas",
};

interface ConjugationData {
  conjugations: any;
  imperativoInDisuse?: boolean;
}

/**
 * Scrapes conjugacao.com.br for authoritative conjugation data
 */
export async function fetchConjugationFromWebsite(
  infinitive: string,
): Promise<ConjugationData | null> {
  const url = `https://www.conjugacao.com.br/verbo-${infinitive}/`;

  try {
    const response = await fetch(url);

    if (!response.ok) {
      console.log(`    ⚠️  Could not fetch from website (${response.status})`);
      return null;
    }

    const html = await response.text();

    // Check if imperativo is marked as "in disuse"
    const imperativoInDisuse =
      html.includes("imperativo") &&
      (html.includes("em desuso") || html.includes("encontra-se em desuso"));

    // Parse conjugations from HTML
    const parsed = parseConjugationsFromHTML(html);

    if (!parsed) {
      console.log(`    ⚠️  Could not parse conjugations from website`);
      return null;
    }

    return {
      conjugations: parsed,
      imperativoInDisuse,
    };
  } catch (error) {
    console.log(
      `    ⚠️  Error fetching from website: ${error instanceof Error ? error.message : String(error)}`,
    );
    return null;
  }
}

/**
 * Parse HTML to extract conjugations
 * Parses the HTML structure from conjugacao.com.br
 */
function parseConjugationsFromHTML(html: string): any | null {
  try {
    // Extract particípio (handle whitespace and nested spans)
    const participioMatch = html.match(
      /<strong>Particípio passado<\/strong>[\s\S]*?<span class="f">([^<]+)<\/span>/i,
    );
    if (!participioMatch) {
      return null;
    }
    const participle = participioMatch[1].trim();

    // Map of tense names on website to our tense IDs
    const tenseMap: Record<string, string> = {
      Presente: "presente",
      "Pretérito Perfeito": "preterito-perfeito",
      "Pretérito Imperfeito": "preterito-imperfeito",
      "Futuro do Presente": "futuro-do-presente",
      "Futuro do Pretérito": "futuro-do-preterito",
      Presente: "presente-do-subjuntivo", // subjunctive present
      "Pretérito Imperfeito": "preterito-imperfeito-do-subjuntivo", // subjunctive imperfect
      Futuro: "futuro-do-subjuntivo",
      "Imperativo Afirmativo": "imperativo",
    };

    // Map person pronouns to our person codes (handle "que" prefix in subjunctive)
    const personMap: Record<string, string> = {
      eu: "1s",
      "que eu": "1s",
      ele: "3s",
      "que ele": "3s",
      ela: "3s",
      "que ela": "3s",
      nós: "1p",
      "que nós": "1p",
      eles: "3p",
      "que eles": "3p",
      elas: "3p",
      "que elas": "3p",
    };

    const conjugations: any = {};

    // Extract verb sections (Indicativo, Subjuntivo, Imperativo)
    const sections = html.split(/<h3 class="verb-tense verb-tense--title">/);

    for (const section of sections) {
      // Skip pronominal/reflexive forms sections
      if (section.includes("Formas Pronominais") || section.match(/-me\b|-se\b|-nos\b/)) {
        continue;
      }

      // Extract tense blocks within each section
      const tenseBlocks = section.split(/<div class="verb-col">/);

      for (const block of tenseBlocks) {
        // Extract tense name
        const tenseNameMatch = block.match(
          /<h4 class="verb-tense verb-tense--subtitle">([^<]+)<\/h4>/,
        );
        if (!tenseNameMatch) continue;

        const tenseName = tenseNameMatch[1].trim();

        // Determine which tense ID to use
        let tenseId: string | null = null;

        // Check if we're in Subjuntivo section
        const isSubjuntivo = section.includes("Subjuntivo");

        if (tenseName === "Presente") {
          tenseId = isSubjuntivo ? "presente-do-subjuntivo" : "presente";
        } else if (tenseName === "Pretérito Imperfeito") {
          tenseId = isSubjuntivo ? "preterito-imperfeito-do-subjuntivo" : "preterito-imperfeito";
        } else if (tenseName === "Pretérito Perfeito") {
          tenseId = "preterito-perfeito";
        } else if (tenseName === "Futuro do Presente") {
          tenseId = "futuro-do-presente";
        } else if (tenseName === "Futuro do Pretérito") {
          tenseId = "futuro-do-preterito";
        } else if (tenseName === "Futuro") {
          tenseId = "futuro-do-subjuntivo";
        } else if (tenseName === "Imperativo Afirmativo") {
          tenseId = "imperativo";
        }

        if (!tenseId) continue;

        // Skip if we already have this tense (avoid overwriting with pronominal forms)
        if (conjugations[tenseId] && Object.keys(conjugations[tenseId]).length > 0) {
          continue;
        }

        // Extract person forms (handle optional whitespace between spans)
        const formMatches = block.matchAll(
          /<span><span>([^<]+)<\/span>\s*<span class="f">([^<]+)<\/span><\/span>/g,
        );

        if (!conjugations[tenseId]) {
          conjugations[tenseId] = {};
        }

        for (const match of formMatches) {
          const person = match[1].trim();
          const form = match[2].trim();
          const personCode = personMap[person];

          if (personCode) {
            conjugations[tenseId][personCode] = form;
          }
        }
      }
    }

    // Special handling for imperativo - use null for 1s
    if (conjugations["imperativo"]) {
      conjugations["imperativo"]["1s"] = null;
    }

    // Verify we have the minimum required tenses
    const requiredTenses = [
      "presente",
      "preterito-perfeito",
      "preterito-imperfeito",
      "futuro-do-presente",
      "presente-do-subjuntivo",
    ];
    for (const tense of requiredTenses) {
      if (!conjugations[tense] || Object.keys(conjugations[tense]).length === 0) {
        return null; // Parsing failed
      }
    }

    return { tenses: conjugations, participle };
  } catch (error) {
    return null;
  }
}

/**
 * Fetch conjugations from website and check for special cases
 * Returns metadata about imperativo usage
 */
export async function checkWebsiteForVerb(infinitive: string): Promise<{
  imperativoInDisuse: boolean;
  websiteAvailable: boolean;
} | null> {
  const url = `https://www.conjugacao.com.br/verbo-${infinitive}/`;

  try {
    const response = await fetch(url);

    if (!response.ok) {
      return null;
    }

    const html = await response.text();

    // Check if imperativo is marked as "in disuse" or "in disuse"
    const imperativoInDisuse =
      (html.includes("imperativo") || html.includes("Imperativo")) &&
      (html.includes("em desuso") ||
        html.includes("encontra-se em desuso") ||
        html.includes("desuso"));

    return {
      imperativoInDisuse,
      websiteAvailable: true,
    };
  } catch (error) {
    return null;
  }
}

/**
 * Update verb conjugations with authoritative website data
 */
export function updateConjugationsFromWebsite(verb: IntermediateVerb, websiteData: any): boolean {
  try {
    // Update conjugations that differ from website
    let updated = false;

    for (const tense of Object.keys(verb.conjugations)) {
      if (websiteData[tense]) {
        for (const person of Object.keys(verb.conjugations[tense])) {
          if (
            websiteData[tense][person] &&
            verb.conjugations[tense][person] !== websiteData[tense][person]
          ) {
            console.log(
              `    → Updating ${tense}.${person}: ${verb.conjugations[tense][person]} → ${websiteData[tense][person]}`,
            );
            verb.conjugations[tense][person] = websiteData[tense][person];
            updated = true;
          }
        }
      }
    }

    return updated;
  } catch (error) {
    return false;
  }
}

/**
 * List of modal verbs that typically don't use imperativo
 */
export const MODAL_VERBS = ["poder", "dever", "querer", "precisar", "necessitar", "costumar"];

/**
 * Check if a verb is a modal verb
 */
export function isModalVerb(infinitive: string): boolean {
  return MODAL_VERBS.includes(infinitive);
}
