import type { IntermediateVerb, Issue } from './types.ts';
import { VertexAI } from '@google-cloud/vertexai';

interface GeminiRequest {
  contents: Array<{
    role: string;
    parts: Array<{ text: string }>;
  }>;
  generationConfig: {
    temperature: number;
    responseMimeType: string;
  };
}

interface GeminiResponse {
  candidates: Array<{
    content: {
      parts: Array<{ text: string }>;
    };
  }>;
}

interface GeminiClientOptions {
  apiKey?: string;
  useAuth?: boolean;
  projectId?: string;
  location?: string;
  debug?: boolean;
}

export class GeminiClient {
  private apiKey?: string;
  private vertexAI?: VertexAI;
  private useAuth: boolean;
  private model: string = 'gemini-2.0-flash-exp';
  private debug: boolean;

  constructor(options: GeminiClientOptions | string) {
    // Backward compatibility: if string passed, treat as API key
    if (typeof options === 'string') {
      this.apiKey = options;
      this.useAuth = false;
      this.debug = false;
    } else {
      this.apiKey = options.apiKey;
      this.useAuth = options.useAuth || false;
      this.debug = options.debug || false;

      // Initialize Vertex AI if using OAuth
      if (this.useAuth) {
        const projectId = options.projectId || process.env.GOOGLE_CLOUD_PROJECT || 'viavereda-gemini';
        const location = options.location || 'us-central1';
        
        this.vertexAI = new VertexAI({
          project: projectId,
          location: location
        });
      } else if (!this.apiKey) {
        throw new Error('Either apiKey or useAuth must be provided');
      }
    }
  }

  private async callAPI(prompt: string): Promise<string> {
    if (this.debug) {
      console.log(`\n[DEBUG] Calling Gemini API with model: ${this.model}`);
      console.log(`[DEBUG] Auth method: ${this.useAuth ? 'Vertex AI (OAuth/ADC)' : 'API Key'}`);
      console.log(`[DEBUG] Prompt length: ${prompt.length} chars`);
      console.log(`[DEBUG] First 200 chars: ${prompt.substring(0, 200)}...`);
    }

    const maxRetries = 3;
    for (let attempt = 0; attempt <= maxRetries; attempt++) {
      try {
        if (this.useAuth && this.vertexAI) {
          // Vertex AI mode (OAuth/ADC)
          const model = this.vertexAI.getGenerativeModel({
            model: this.model,
            generationConfig: {
              temperature: 0.1,
              responseMimeType: 'application/json'
            }
          });

          const result = await model.generateContent(prompt);
          const response = result.response;
          
          if (!response.candidates?.[0]?.content?.parts?.[0]?.text) {
            throw new Error('Gemini API returned empty response');
          }

          const responseText = response.candidates[0].content.parts[0].text;

          if (this.debug) {
            console.log(`[DEBUG] Response length: ${responseText.length} chars`);
            console.log(`[DEBUG] First 200 chars: ${responseText.substring(0, 200)}...`);
          }

          return responseText;
        } else {
          // API Key mode (Generative Language API)
          const url = `https://generativelanguage.googleapis.com/v1beta/models/${this.model}:generateContent?key=${this.apiKey}`;
          
          const requestBody: GeminiRequest = {
            contents: [{
              role: 'user',
              parts: [{ text: prompt }],
            }],
            generationConfig: {
              temperature: 0.1,
              responseMimeType: 'application/json',
            },
          };

          const response = await fetch(url, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify(requestBody),
          });

          if (!response.ok) {
            const errorText = await response.text();

            // Parse error details if JSON
            let errorDetails = errorText;
            try {
              const errorJson = JSON.parse(errorText);
              errorDetails = errorJson.error?.message || errorText;
            } catch {
              // Keep raw text if not JSON
            }

            if (response.status === 429 && attempt < maxRetries) {
              const delay = Math.pow(2, attempt) * 1000;
              console.log(`  ⚠️  Rate limit (429): ${errorDetails}`);
              console.log(`     Retrying in ${delay}ms...`);
              await new Promise(resolve => setTimeout(resolve, delay));
              continue;
            }

            throw new Error(`Gemini API error (${response.status}): ${errorDetails}`);
          }

          const data = await response.json() as GeminiResponse;

          if (!data.candidates?.[0]?.content?.parts?.[0]?.text) {
            throw new Error('Gemini API returned empty response');
          }

          const responseText = data.candidates[0].content.parts[0].text;

          if (this.debug) {
            console.log(`[DEBUG] Response length: ${responseText.length} chars`);
            console.log(`[DEBUG] First 200 chars: ${responseText.substring(0, 200)}...`);
          }

          return responseText;
        }
      } catch (error) {
        if (attempt === maxRetries) {
          throw error;
        }
        const delay = Math.pow(2, attempt) * 1000;
        console.log(`  ⚠️  Retry ${attempt + 1}/${maxRetries} after ${delay}ms`);
        await new Promise(resolve => setTimeout(resolve, delay));
      }
    }

    throw new Error('Unreachable');
  }

  async validateConjugations(verb: IntermediateVerb): Promise<Issue[]> {
    const prompt = `You are an expert Brazilian Portuguese linguist validating verb conjugations.

Verb: ${verb.infinitive} (${verb.translation})
Irregular: ${verb.isIrregular}
Reflexive: ${verb.isReflexive || false}

CONJUGATIONS:
${JSON.stringify(verb.conjugations, null, 2)}

VALIDATION TASKS:
1. Verify each conjugation is grammatically correct
2. Check irregular forms match the isIrregular flag
3. Verify reflexive pronouns if isReflexive is true
4. Ensure consistency across all tenses

Return ONLY valid JSON:
{
  "issues": [
    {
      "type": "conjugation",
      "field": "tense.person",
      "severity": "error",
      "message": "Clear explanation"
    }
  ]
}

If no issues: {"issues": []}`;

    const responseText = await this.callAPI(prompt);
    try {
      const response = JSON.parse(responseText);

      if (!response || typeof response !== 'object') {
        throw new Error('Invalid response structure from Gemini');
      }
      return Array.isArray(response.issues) ? response.issues : [];
    } catch (error) {
      if (error instanceof SyntaxError) {
        throw new Error(`Failed to parse Gemini response as JSON: ${responseText.substring(0, 200)}`);
      }
      throw error;
    }
  }

  async validateSentences(verb: IntermediateVerb): Promise<Issue[]> {
    const prompt = `You are an expert Brazilian Portuguese linguist validating sentence templates.

Verb: ${verb.infinitive} (${verb.translation})
CEFR Level: ${verb.cefrLevel}
Reflexive: ${verb.isReflexive || false}

SENTENCE TEMPLATES:
${JSON.stringify(verb.sentenceTemplates, null, 2)}

VALIDATION TASKS:
1. Grammar: sentences must be grammatically correct
2. Naturalness: must sound natural to native speakers
3. Context: must suit verb meaning and CEFR level
4. Pedagogy: must clearly demonstrate tense usage
5. Placeholder: must contain exactly one "____"

Return ONLY valid JSON:
{
  "issues": [
    {
      "type": "sentence",
      "field": "sentenceTemplates.tense",
      "severity": "error",
      "message": "Clear explanation"
    }
  ]
}

If no issues: {"issues": []}`;

    const responseText = await this.callAPI(prompt);
    try {
      const response = JSON.parse(responseText);

      if (!response || typeof response !== 'object') {
        throw new Error('Invalid response structure from Gemini');
      }
      return Array.isArray(response.issues) ? response.issues : [];
    } catch (error) {
      if (error instanceof SyntaxError) {
        throw new Error(`Failed to parse Gemini response as JSON: ${responseText.substring(0, 200)}`);
      }
      throw error;
    }
  }

  async regenerateConjugations(verb: IntermediateVerb, issues: Issue[]): Promise<void> {
    const prompt = `You are an expert Brazilian Portuguese linguist. Regenerate correct conjugations for this verb.

Verb: ${verb.infinitive} (${verb.translation})
Irregular: ${verb.isIrregular}
Reflexive: ${verb.isReflexive || false}

PREVIOUS CONJUGATIONS (HAD ERRORS):
${JSON.stringify(verb.conjugations, null, 2)}

VALIDATION FEEDBACK:
${issues.map(i => `- [${i.field}] ${i.message}`).join('\n')}

Your task: Generate corrected conjugations that address ALL feedback above.

Return ONLY valid JSON with this structure:
{
  "presente": {"eu": "...", "voce_ele_ela": "...", "nos": "...", "voces_eles_elas": "..."},
  "preteritoPerfeito": {"eu": "...", "voce_ele_ela": "...", "nos": "...", "voces_eles_elas": "..."},
  "preteritoImperfeito": {"eu": "...", "voce_ele_ela": "...", "nos": "...", "voces_eles_elas": "..."},
  "futuroDoPresente": {"eu": "...", "voce_ele_ela": "...", "nos": "...", "voces_eles_elas": "..."},
  "futuroDoPreterito": {"eu": "...", "voce_ele_ela": "...", "nos": "...", "voces_eles_elas": "..."},
  "presenteDoSubjuntivo": {"eu": "...", "voce_ele_ela": "...", "nos": "...", "voces_eles_elas": "..."},
  "preteritoImperfeitoDoSubjuntivo": {"eu": "...", "voce_ele_ela": "...", "nos": "...", "voces_eles_elas": "..."},
  "futuroDoSubjuntivo": {"eu": "...", "voce_ele_ela": "...", "nos": "...", "voces_eles_elas": "..."},
  "imperativo": {"eu": "-", "voce_ele_ela": "...", "nos": "...", "voces_eles_elas": "..."},
  "gerundioParticipio": {"eu": "gerund/participle", "voce_ele_ela": "gerund/participle", "nos": "gerund/participle", "voces_eles_elas": "gerund/participle"}
}`;

    const responseText = await this.callAPI(prompt);
    try {
      const response = JSON.parse(responseText);

      if (!response || typeof response !== 'object') {
        throw new Error('Invalid response structure from Gemini');
      }
      verb.conjugations = response;
    } catch (error) {
      if (error instanceof SyntaxError) {
        throw new Error(`Failed to parse Gemini response as JSON: ${responseText.substring(0, 200)}`);
      }
      throw error;
    }
  }

  async regenerateSentences(verb: IntermediateVerb, issues: Issue[]): Promise<void> {
    const prompt = `You are an expert Brazilian Portuguese linguist. Generate corrected sentence templates.

Verb: ${verb.infinitive} (${verb.translation})
CEFR Level: ${verb.cefrLevel}
Reflexive: ${verb.isReflexive || false}

PREVIOUS SENTENCES (HAD ERRORS):
${JSON.stringify(verb.sentenceTemplates, null, 2)}

VALIDATION FEEDBACK:
${issues.map(i => `- [${i.field}] ${i.message}`).join('\n')}

Your task: Generate corrected sentence templates that address ALL feedback above.

Requirements:
- Use "____" (4 underscores) as placeholder for conjugation
- Sentences must work with any grammatical person
- 7-15 words per sentence
- Natural, contextually appropriate for CEFR ${verb.cefrLevel}
- For reflexive verbs, placeholder includes reflexive pronoun

Return ONLY valid JSON:
{
  "presente": "sentence with ____",
  "preteritoPerfeito": "sentence with ____",
  "preteritoImperfeito": "sentence with ____",
  "futuroDoPresente": "sentence with ____",
  "futuroDoPreterito": "sentence with ____",
  "presenteDoSubjuntivo": "sentence with ____",
  "preteritoImperfeitoDoSubjuntivo": "sentence with ____",
  "futuroDoSubjuntivo": "sentence with ____",
  "imperativo": "sentence with ____",
  "gerundioParticipio": "sentence with ____"
}`;

    const responseText = await this.callAPI(prompt);
    try {
      const response = JSON.parse(responseText);

      if (!response || typeof response !== 'object') {
        throw new Error('Invalid response structure from Gemini');
      }
      verb.sentenceTemplates = response;
    } catch (error) {
      if (error instanceof SyntaxError) {
        throw new Error(`Failed to parse Gemini response as JSON: ${responseText.substring(0, 200)}`);
      }
      throw error;
    }
  }
}
