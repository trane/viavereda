import type { IntermediateVerb } from './types.ts';

// Map of tu/vós forms to você/vocês forms for Brazilian Portuguese
const PERSON_MAPPING = {
  'tu': 'voce_ele_ela',     // Not used in BR, but keep for reference
  'você': 'voce_ele_ela',
  'ele/ela': 'voce_ele_ela',
  'nós': 'nos',
  'vós': 'voces_eles_elas', // Not used in BR
  'vocês': 'voces_eles_elas',
  'eles/elas': 'voces_eles_elas',
};

interface ConjugationData {
  conjugations: any;
  imperativoInDisuse?: boolean;
}

/**
 * Scrapes conjugacao.com.br for authoritative conjugation data
 */
export async function fetchConjugationFromWebsite(infinitive: string): Promise<ConjugationData | null> {
  const url = `https://www.conjugacao.com.br/verbo-${infinitive}/`;

  try {
    const response = await fetch(url);

    if (!response.ok) {
      console.log(`    ⚠️  Could not fetch from website (${response.status})`);
      return null;
    }

    const html = await response.text();

    // Check if imperativo is marked as "in disuse"
    const imperativoInDisuse = html.includes('imperativo') &&
                                (html.includes('em desuso') || html.includes('encontra-se em desuso'));

    // Parse conjugations from HTML
    const conjugations = parseConjugationsFromHTML(html);

    if (!conjugations) {
      console.log(`    ⚠️  Could not parse conjugations from website`);
      return null;
    }

    return {
      conjugations,
      imperativoInDisuse,
    };
  } catch (error) {
    console.log(`    ⚠️  Error fetching from website: ${error instanceof Error ? error.message : String(error)}`);
    return null;
  }
}

/**
 * Parse HTML to extract conjugations
 * Note: This is a simplified parser - may need adjustments based on actual HTML structure
 */
function parseConjugationsFromHTML(html: string): any | null {
  try {
    // The website uses a specific structure - we'll extract the relevant parts
    // This is a basic implementation that looks for patterns in the HTML

    const conjugations: any = {
      presente: {},
      preteritoPerfeito: {},
      preteritoImperfeito: {},
      futuroDoPresente: {},
      futuroDoPreterito: {},
      presenteDoSubjuntivo: {},
      preteritoImperfeitoDoSubjuntivo: {},
      futuroDoSubjuntivo: {},
      imperativo: {},
      gerundioParticipio: {},
    };

    // Extract gerúndio and particípio (they appear as single forms)
    const gerundioMatch = html.match(/Gerúndio[:\s]+(\w+)/i);
    const participioMatch = html.match(/Particípio[:\s]+(\w+)/i);

    if (gerundioMatch && participioMatch) {
      const combined = `${gerundioMatch[1]}/${participioMatch[1]}`;
      conjugations.gerundioParticipio = {
        eu: combined,
        voce_ele_ela: combined,
        nos: combined,
        voces_eles_elas: combined,
      };
    }

    // For other tenses, we need more sophisticated parsing
    // This is a placeholder - actual implementation would parse the HTML tables/lists

    return null; // Return null for now - we'll use WebFetch with LLM parsing instead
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
    const imperativoInDisuse = (html.includes('imperativo') || html.includes('Imperativo')) &&
                                (html.includes('em desuso') || html.includes('encontra-se em desuso') || html.includes('desuso'));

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
export function updateConjugationsFromWebsite(
  verb: IntermediateVerb,
  websiteData: any
): boolean {
  try {
    // Update conjugations that differ from website
    let updated = false;

    for (const tense of Object.keys(verb.conjugations)) {
      if (websiteData[tense]) {
        for (const person of Object.keys(verb.conjugations[tense])) {
          if (websiteData[tense][person] &&
              verb.conjugations[tense][person] !== websiteData[tense][person]) {
            console.log(`    → Updating ${tense}.${person}: ${verb.conjugations[tense][person]} → ${websiteData[tense][person]}`);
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
export const MODAL_VERBS = [
  'poder',
  'dever',
  'querer',
  'precisar',
  'necessitar',
  'costumar',
];

/**
 * Check if a verb is a modal verb
 */
export function isModalVerb(infinitive: string): boolean {
  return MODAL_VERBS.includes(infinitive);
}
