import type { IntermediateVerb, Issue } from "./types.ts";
import { readdir, readFile, writeFile } from "node:fs/promises";
import { join } from "node:path";
import { datasetPaths } from "./dataset-paths.ts";
import { extractAndReplaceVerb, validateVerbPlacement } from "./blank-replacement.ts";

export type ClaudeModel = "opus" | "sonnet";

interface Message {
  role: "user" | "assistant";
  content: string;
}

interface AnthropicRequest {
  model: string;
  max_tokens: number;
  messages: Message[];
  system?: string;
  temperature?: number;
}

interface AnthropicResponse {
  content: Array<{ type: string; text: string }>;
  usage?: {
    input_tokens: number;
    output_tokens: number;
  };
}

export type ValidationProvider = "anthropic" | "local";

export interface ValidationConfig {
  provider: ValidationProvider;
  anthropicApiKey?: string;
  localUrl?: string;
  localModel?: string;
  debug?: boolean;
  model?: ClaudeModel;
}

export class ClaudeValidationClient {
  private config: ValidationConfig;
  private model: string;
  private modelType: ClaudeModel;
  private debug: boolean;

  constructor(
    config: string | ValidationConfig,
    debug: boolean = false,
    model: ClaudeModel = "opus",
  ) {
    if (typeof config === "string") {
      // Legacy mode: assume Anthropic
      this.config = {
        provider: "anthropic",
        anthropicApiKey: config,
        debug,
        model,
      };
    } else {
      this.config = config;
    }

    this.debug = this.config.debug ?? false;
    this.modelType = this.config.model ?? "opus";
    this.model = this.getModelId(this.modelType);

    this.validateConfig();

    if (this.debug) {
      console.log(
        `[DEBUG] ClaudeValidationClient initialized with provider: ${this.config.provider}, model: ${this.modelType} (${this.model})`,
      );
    }
  }

  private validateConfig(): void {
    if (this.config.provider === "anthropic") {
      if (!this.config.anthropicApiKey) {
        throw new Error("ANTHROPIC_API_KEY required when using anthropic provider");
      }
    }

    if (this.config.provider === "local") {
      if (!this.config.localUrl) {
        throw new Error("LOCAL_LLM_URL required for local provider");
      }
    }

    if (!["anthropic", "local"].includes(this.config.provider)) {
      throw new Error(`Invalid provider: ${this.config.provider}. Must be 'anthropic' or 'local'`);
    }
  }

  /**
   * Maps model parameter to Anthropic API model ID
   */
  private getModelId(model: ClaudeModel): string {
    const modelMap: Record<ClaudeModel, string> = {
      opus: "claude-opus-4-5-20251101",
      sonnet: "claude-sonnet-4-5-20250929",
    };
    return modelMap[model];
  }

  /**
   * Maps intermediate format tense names (camelCase) back to source format (kebab-case)
   */
  private mapTenseToKebabCase(camelTense: string): string {
    const reverseMap: Record<string, string> = {
      presente: "presente",
      preteritoPerfeito: "preterito-perfeito",
      preteritoImperfeito: "preterito-imperfeito",
      futuroDoPresente: "futuro-do-presente",
      futuroDoPreterito: "futuro-do-preterito",
      presenteDoSubjuntivo: "presente-do-subjuntivo",
      preteritoImperfeitoDoSubjuntivo: "preterito-imperfeito-do-subjuntivo",
      futuroDoSubjuntivo: "futuro-do-subjuntivo",
      imperativo: "imperativo",
      gerundioParticipio: "gerundio-participio",
      "preteritoPerfeito Composto": "preterito-perfeito-composto",
      "maisQuePerfeito Composto": "mais-que-perfeito-composto",
      futuroComposto: "futuro-composto",
    };
    return reverseMap[camelTense] || camelTense;
  }

  /**
   * Finds and updates ALL sentence files for a given lemma-tense combination
   * Returns number of files updated (0 if new file created)
   */
  private async updateSentenceSourceFile(
    lemma: string,
    tense: string, // camelCase
    newTemplate: string,
    cefrLevel: string,
    verbForm: string,
    blankMetadata: {
      verbPosition: number;
      wordCount: number;
      triggerWord: string | null;
      clausePosition: string;
    },
  ): Promise<number> {
    const kebabTense = this.mapTenseToKebabCase(tense);
    const sentencesDir = datasetPaths.source.sentences;

    // Find ALL existing sentence files for this lemma-tense combination
    // Must match EXACT tense (not partial matches like "presente" matching "presente-do-subjuntivo")
    const allFiles = await readdir(sentencesDir);

    // Strategy: Exact prefix match
    // File format: {lemma}-{tense}-{context}-{number}.json
    // Example: "abrir-presente-porta-001.json" OR "abrir-futuro-do-presente-amanha-001.json"
    const prefix = `${lemma}-${kebabTense}-`;
    const matchingFiles: string[] = [];

    for (const file of allFiles) {
      if (!file.endsWith(".json")) continue;
      if (!file.startsWith(prefix)) continue;

      // Check if this is the exact tense or a longer tense that starts with the same words
      // Example: looking for "presente" should NOT match "presente-do-subjuntivo"
      // But looking for "futuro-do-presente" SHOULD match "futuro-do-presente-..."

      // Get what comes after the prefix
      const afterPrefix = file.substring(prefix.length);

      // If the next part starts with another tense indicator, skip it
      // Tense indicators: "do-", "composto", "perfeito", "imperfeito"
      const tenseIndicators = ["do-", "composto-", "perfeito-", "imperfeito-"];
      const hasExtension = tenseIndicators.some((indicator) => afterPrefix.startsWith(indicator));

      if (hasExtension) {
        // This file has a longer tense name, skip it
        continue;
      }

      matchingFiles.push(file);
    }

    if (matchingFiles.length > 0) {
      // Update ALL matching files
      for (const file of matchingFiles) {
        const filePath = join(sentencesDir, file);
        const content = await readFile(filePath, "utf-8");
        const sentenceData = JSON.parse(content);

        // Update template and metadata with blank replacement metadata
        sentenceData.template = newTemplate;
        sentenceData.metadata.generatedFrom = "opus-regeneration";
        sentenceData.metadata.form = verbForm;
        sentenceData.metadata.verbPosition = blankMetadata.verbPosition;
        sentenceData.metadata.wordCount = blankMetadata.wordCount;
        sentenceData.metadata.triggerWord = blankMetadata.triggerWord;
        sentenceData.metadata.clausePosition = blankMetadata.clausePosition;
        sentenceData.vocabLevel = cefrLevel;

        // Update blanks array with correct position
        if (sentenceData.blanks && sentenceData.blanks[0]) {
          sentenceData.blanks[0].position = blankMetadata.verbPosition;
        }

        await writeFile(filePath, JSON.stringify(sentenceData, null, 2), "utf-8");

        if (this.debug) {
          console.log(`[DEBUG] Updated existing file: ${file}`);
        }
      }
      return matchingFiles.length;
    } else {
      // Create new file (shouldn't happen often, but handle gracefully)
      const id = `${lemma}-${kebabTense}-opus-001`;
      const filePath = join(sentencesDir, `${id}.json`);

      const sentenceData = {
        id,
        template: newTemplate,
        blanks: [
          {
            position: blankMetadata.verbPosition,
            type: "form",
            valid: [
              {
                lemma,
                tense: kebabTense,
              },
            ],
          },
        ],
        vocabLevel: cefrLevel,
        metadata: {
          generatedFrom: "opus-regeneration",
          originalTense: kebabTense,
          lemma,
          form: verbForm,
          verbPosition: blankMetadata.verbPosition,
          wordCount: blankMetadata.wordCount,
          triggerWord: blankMetadata.triggerWord,
          clausePosition: blankMetadata.clausePosition,
        },
      };

      await writeFile(filePath, JSON.stringify(sentenceData, null, 2), "utf-8");

      if (this.debug) {
        console.log(`[DEBUG] Created new file: ${id}.json`);
      }
      return 0;
    }
  }

  private async callAPIAnthropic(prompt: string, systemPrompt: string): Promise<string> {
    if (this.debug) {
      console.log(`\n[DEBUG] Calling Claude API with model: ${this.model}`);
      console.log(`[DEBUG] Prompt length: ${prompt.length} chars`);
      console.log(`[DEBUG] System prompt length: ${systemPrompt.length} chars`);
    }

    const messages: Message[] = [{ role: "user", content: prompt }];

    const requestBody: AnthropicRequest = {
      model: this.model,
      max_tokens: 4096,
      messages,
      system: systemPrompt,
      temperature: 0.1,
    };

    const maxRetries = 3;
    for (let attempt = 0; attempt <= maxRetries; attempt++) {
      try {
        const response = await fetch("https://api.anthropic.com/v1/messages", {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            "x-api-key": this.config.anthropicApiKey!,
            "anthropic-version": "2023-06-01",
          },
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
            await new Promise((resolve) => setTimeout(resolve, delay));
            continue;
          }

          throw new Error(`Claude API error (${response.status}): ${errorDetails}`);
        }

        const data = (await response.json()) as AnthropicResponse;

        if (!data.content || data.content.length === 0) {
          throw new Error("Claude API returned empty content array");
        }

        const responseText = data.content[0].text;

        if (this.debug) {
          console.log(`[DEBUG] Response length: ${responseText.length} chars`);
          console.log(
            `[DEBUG] Token usage: ${data.usage?.input_tokens || 0} in, ${data.usage?.output_tokens || 0} out`,
          );
        }

        return responseText;
      } catch (error) {
        if (attempt === maxRetries) {
          throw error;
        }
        const delay = Math.pow(2, attempt) * 1000;
        console.log(`  ⚠️  Retry ${attempt + 1}/${maxRetries} after ${delay}ms`);
        await new Promise((resolve) => setTimeout(resolve, delay));
      }
    }

    throw new Error("Unreachable");
  }

  private async callAPILocal(prompt: string, systemPrompt: string): Promise<string> {
    const messages: any[] = [];

    if (systemPrompt) {
      messages.push({ role: "system", content: systemPrompt });
    }
    messages.push({ role: "user", content: prompt });

    const url = `${this.config.localUrl}/v1/chat/completions`;

    const maxRetries = 3;
    for (let attempt = 0; attempt <= maxRetries; attempt++) {
      try {
        const response = await fetch(url, {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            Authorization: "Bearer dummy-key",
          },
          body: JSON.stringify({
            messages,
            temperature: 0.6,
            max_tokens: 8192,
          }),
        });

        if (!response.ok) {
          const errorText = await response.text();

          if (response.status === 429 && attempt < maxRetries) {
            const delay = Math.pow(2, attempt) * 1000;
            console.log(`  ⚠️  Rate limit (429): Retrying in ${delay}ms...`);
            await new Promise((resolve) => setTimeout(resolve, delay));
            continue;
          }

          throw new Error(
            `Local LLM error (${response.status}): ${errorText}\n` +
              `URL: ${url}\nCheck that LM Studio is running`,
          );
        }

        const data = (await response.json()) as any;

        if (!data.choices?.[0]?.message?.content) {
          throw new Error(
            "Local LLM returned invalid response format. " +
              'Expected: {choices: [{message: {content: "..."}}]}',
          );
        }

        const responseText = data.choices[0].message.content;

        if (this.debug) {
          console.log(`[DEBUG] Local response length: ${responseText.length} chars`);
          console.log(
            `[DEBUG] Token usage: ${data.usage?.prompt_tokens || 0} in, ${data.usage?.completion_tokens || 0} out`,
          );
        }

        return responseText;
      } catch (error) {
        if (attempt === maxRetries) {
          throw error;
        }
        const delay = Math.pow(2, attempt) * 1000;
        console.log(`  ⚠️  Retry ${attempt + 1}/${maxRetries} after ${delay}ms`);
        await new Promise((resolve) => setTimeout(resolve, delay));
      }
    }

    throw new Error("Unreachable");
  }

  private async callAPI(prompt: string, systemPrompt: string): Promise<string> {
    if (this.config.provider === "anthropic") {
      return this.callAPIAnthropic(prompt, systemPrompt);
    } else {
      return this.callAPILocal(prompt, systemPrompt);
    }
  }

  async validateConjugations(verb: IntermediateVerb): Promise<Issue[]> {
    const systemPrompt = `You are an expert Brazilian Portuguese linguist validating verb conjugations. Return ONLY valid JSON with no markdown formatting.`;

    const prompt = `Validate these verb conjugations:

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

Return ONLY valid JSON (no markdown):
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

    const responseText = await this.callAPI(prompt, systemPrompt);
    try {
      // Try to extract JSON from markdown if present
      const jsonMatch = responseText.match(/```json\n([\s\S]*?)\n```/);
      const jsonText = jsonMatch ? jsonMatch[1] : responseText;

      const response = JSON.parse(jsonText.trim());

      if (!response || typeof response !== "object") {
        throw new Error("Invalid response structure from Claude");
      }
      return Array.isArray(response.issues) ? response.issues : [];
    } catch (error) {
      if (error instanceof SyntaxError) {
        throw new Error(
          `Failed to parse Claude response as JSON: ${responseText.substring(0, 200)}`,
        );
      }
      throw error;
    }
  }

  async validateSentences(verb: IntermediateVerb): Promise<Issue[]> {
    const systemPrompt = `You are an expert Brazilian Portuguese linguist validating sentence templates. Return ONLY valid JSON with no markdown formatting.`;

    const prompt = `Validate these sentence templates:

Verb: ${verb.infinitive} (${verb.translation})
CEFR Level: ${verb.cefrLevel}
Reflexive: ${verb.isReflexive || false}

SENTENCE TEMPLATES:
${JSON.stringify(verb.sentenceTemplates, null, 2)}

IMPORTANT CONTEXT:
These are TEMPLATES that work with ANY grammatical person (eu, você/ele/ela, nós, vocês/eles/elas).
The blank "____" will be filled with the appropriate conjugation for each person AT USAGE TIME.
Templates should NOT contain explicit subject pronouns like "Eu", "Ele", "Nós", etc.

DO NOT validate the template fragment itself - validate that it WILL BE correct when filled!

VALIDATION METHODOLOGY:
For each template, mentally fill the blank with correct conjugations and check if the resulting sentences are valid:

Example: Template "Ontem ____ uma nova empresa."
→ Fill with "constituí" (eu) = "Ontem constituí uma nova empresa." ✓ VALID
→ Fill with "constituiu" (ele) = "Ontem constituiu uma nova empresa." ✓ VALID
→ Fill with "constituímos" (nós) = "Ontem constituímos uma nova empresa." ✓ VALID
→ VERDICT: Template is VALID (all forms work)

Example: Template "Eu ____ muito feliz."
→ Has explicit "Eu" - does not work with other persons
→ VERDICT: Template is INVALID (not person-agnostic)

CORRECT TEMPLATES (all are valid):
✓ "____ muito feliz hoje." → When filled: "Estou/Está/Estamos/Estão muito feliz hoje"
✓ "____ ao mercado ontem." → When filled: "Fui/Foi/Fomos/Foram ao mercado ontem"
✓ "Ontem ____ uma empresa." → When filled: "Ontem constituí/constituiu/constituímos uma empresa"
✓ "____ de mais tempo." → When filled: "Preciso/Precisa/Precisamos de mais tempo"

INCORRECT TEMPLATES (reject these):
✗ "Eu ____ muito feliz." (explicit subject - not flexible)
✗ "Ontem ____ sair cedo." (missing preposition - "precisar de")
✗ "no mercado ____." (blank at wrong position)
✗ "____ ____ duas vezes." (multiple blanks)

VALIDATION TASKS:
1. Grammar: When filled, will sentences be grammatically correct?
2. Naturalness: When filled, will they sound natural to native speakers?
3. Context: Does context suit verb meaning and CEFR level?
4. Pedagogy: Will filled sentences clearly demonstrate tense usage?
5. Placeholder: Must contain exactly one "____" in the correct position
6. Flexibility: Must NOT have explicit subjects (must work with all persons)

ONLY report ACTUAL ERRORS. Minor style suggestions are NOT errors.

Return ONLY valid JSON (no markdown):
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

    const responseText = await this.callAPI(prompt, systemPrompt);
    try {
      // Try to extract JSON from markdown if present
      const jsonMatch = responseText.match(/```json\n([\s\S]*?)\n```/);
      const jsonText = jsonMatch ? jsonMatch[1] : responseText;

      const response = JSON.parse(jsonText.trim());

      if (!response || typeof response !== "object") {
        throw new Error("Invalid response structure from Claude");
      }
      return Array.isArray(response.issues) ? response.issues : [];
    } catch (error) {
      if (error instanceof SyntaxError) {
        throw new Error(
          `Failed to parse Claude response as JSON: ${responseText.substring(0, 200)}`,
        );
      }
      throw error;
    }
  }

  async regenerateConjugations(verb: IntermediateVerb, issues: Issue[]): Promise<void> {
    const systemPrompt = `You are an expert Brazilian Portuguese linguist. Return ONLY valid JSON with no markdown formatting.`;

    const prompt = `Regenerate correct conjugations for this verb:

Verb: ${verb.infinitive} (${verb.translation})
Irregular: ${verb.isIrregular}
Reflexive: ${verb.isReflexive || false}

PREVIOUS CONJUGATIONS (HAD ERRORS):
${JSON.stringify(verb.conjugations, null, 2)}

VALIDATION FEEDBACK:
${issues.map((i) => `- [${i.field}] ${i.message}`).join("\n")}

Your task: Generate corrected conjugations that address ALL feedback above.

Return ONLY valid JSON (no markdown):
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

    const responseText = await this.callAPI(prompt, systemPrompt);
    try {
      // Try to extract JSON from markdown if present
      const jsonMatch = responseText.match(/```json\n([\s\S]*?)\n```/);
      const jsonText = jsonMatch ? jsonMatch[1] : responseText;

      const response = JSON.parse(jsonText.trim());

      if (!response || typeof response !== "object") {
        throw new Error("Invalid response structure from Claude");
      }
      verb.conjugations = response;
    } catch (error) {
      if (error instanceof SyntaxError) {
        throw new Error(
          `Failed to parse Claude response as JSON: ${responseText.substring(0, 200)}`,
        );
      }
      throw error;
    }
  }

  /**
   * Regenerates sentences and writes them back to source files (NEW DATA MODEL)
   * This is the correct method to use in the new pipeline
   * Uses two-step process: generate complete sentences, then replace verb with blank
   */
  async regenerateSentencesToSourceFiles(verb: IntermediateVerb, issues: Issue[]): Promise<number> {
    // First, regenerate complete sentences (NOT templates with blanks)
    const completeSentences = await this.regenerateCompleteSentences(verb, issues);

    // Now process each sentence: replace verb with blank and write to source file
    let updatedCount = 0;
    for (const [tense, sentence] of Object.entries(completeSentences)) {
      try {
        // Get the verb form for this tense (use "eu" person as reference)
        const tenseConjugations = verb.conjugations[tense];
        if (!tenseConjugations) {
          if (this.debug) {
            console.log(`[DEBUG] No conjugations for tense: ${tense}`);
          }
          continue;
        }

        // Use "eu" form as the reference form
        const verbForm = tenseConjugations["eu"] || tenseConjugations["voce_ele_ela"];
        if (!verbForm || verbForm === "-") {
          if (this.debug) {
            console.log(`[DEBUG] No valid verb form for ${verb.infinitive}/${tense}`);
          }
          continue;
        }

        // Step 1: Replace verb with blank using deterministic replacement
        const { template, metadata } = extractAndReplaceVerb(sentence, verbForm);

        // Step 2: Validate verb placement
        validateVerbPlacement(template, metadata, {
          minWordCount: 7,
        });

        // Step 3: Write to source files with full metadata
        await this.updateSentenceSourceFile(
          verb.infinitive,
          tense,
          template,
          verb.cefrLevel || "A1",
          verbForm,
          {
            verbPosition: metadata.verbPosition,
            wordCount: metadata.wordCount,
            triggerWord: metadata.triggerWord,
            clausePosition: metadata.clausePosition,
          },
        );
        updatedCount++;
      } catch (error) {
        if (this.debug) {
          const errorMsg = error instanceof Error ? error.message : String(error);
          console.log(`[DEBUG] Failed to update ${verb.infinitive}-${tense}: ${errorMsg}`);
        }
      }
    }

    return updatedCount;
  }

  /**
   * Regenerates COMPLETE sentences (not templates with blanks)
   * Returns a map of tense -> complete sentence
   */
  private async regenerateCompleteSentences(
    verb: IntermediateVerb,
    issues: Issue[],
  ): Promise<Record<string, string>> {
    const systemPrompt = `You are an expert Brazilian Portuguese linguist. Return ONLY valid JSON with no markdown formatting.`;

    // Build Sonnet-specific critical constraints section if using Sonnet
    const criticalConstraintsSection =
      this.modelType === "sonnet"
        ? `

CRITICAL CONSTRAINTS (you violated these before):
- Minimum 7 words, ideal 7-15 words
- Must be natural and conversational
- Must demonstrate the verb form clearly
- Avoid overly simple constructions like "Eu sou feliz" (only 3 words!)

Previous attempt was rejected for: ${issues.map((i) => i.message).join("; ")}
`
        : "";

    if (this.debug && this.modelType === "sonnet") {
      console.log("[DEBUG] Adding Sonnet-specific critical constraints to prompt");
    }

    // Get representative verb forms for each tense (use "eu" person)
    const verbForms: Record<string, string> = {};
    for (const [tense, conjugations] of Object.entries(verb.conjugations)) {
      const form = conjugations["eu"] || conjugations["voce_ele_ela"];
      if (form && form !== "-") {
        verbForms[tense] = form;
      }
    }

    const prompt = `Generate corrected COMPLETE sentences that fix the reported issues:

Verb: ${verb.infinitive} (${verb.translation})
CEFR Level: ${verb.cefrLevel}
Reflexive: ${verb.isReflexive || false}

VERB FORMS TO USE (use "eu" person conjugations):
${Object.entries(verbForms)
  .map(([tense, form]) => `${tense}: "${form}"`)
  .join("\n")}

PREVIOUS SENTENCES (HAD ERRORS):
${JSON.stringify(verb.sentenceTemplates, null, 2)}

VALIDATION FEEDBACK (MUST FIX ALL ERROR-LEVEL ISSUES):
${issues.map((i) => `- [${i.field}] ${i.severity === "error" ? "❌" : "⚠️"} ${i.message}`).join("\n")}${criticalConstraintsSection}

CRITICAL INSTRUCTIONS - READ CAREFULLY:

1. Generate COMPLETE sentences (NOT templates with blanks)
   - Use the exact verb forms provided above (e.g., use "estou" for presente, not "____")
   - The sentence should be complete and grammatically correct
   - Example: "Estou muito feliz hoje." (NOT "____ muito feliz hoje.")

2. For ERROR-level issues (❌), you MUST fix or change the sentence:
   - If error says "missing [word]" → ADD that word to the sentence
   - If error says "incorrect [word]" → REPLACE that word in the sentence
   - If error says "too advanced/complex" → SIMPLIFY the sentence (use simpler words/structure)
   - If error says "incomplete" → COMPLETE the sentence

3. The output MUST be DIFFERENT from the input when there are errors
   - Check: Did you actually change something?
   - If your output matches the input exactly, you FAILED

4. Warning-level issues (⚠️) are optional to address

Requirements for ALL sentences:
- Use the EXACT verb form provided for each tense
- Sentences must work with the "eu" person (first person singular)
- 7-15 words per sentence
- Natural, contextually appropriate for CEFR ${verb.cefrLevel}
- For reflexive verbs, include reflexive pronoun (me, te, se, nos, se)

CEFR ${verb.cefrLevel} Guidelines:
${
  verb.cefrLevel === "A1"
    ? `- Use simple, concrete contexts (daily activities, basic emotions, common situations)
- Avoid complex grammatical structures (conditionals with subjunctive, causal constructions)
- Use common, everyday vocabulary
- Keep sentences straightforward and direct
Examples for A1: "Estou muito feliz hoje.", "Fui ao mercado ontem.", "Estou cansado agora."`
    : ""
}
${
  verb.cefrLevel === "A2"
    ? `- Use familiar contexts (work, family, shopping, local area)
- Simple conditionals OK, but avoid nested clauses
- Vocabulary can be slightly more varied
Examples for A2: "Sou professor na escola.", "Vou viajar amanhã.", "Estou estudando muito."`
    : ""
}
${
  verb.cefrLevel === "B1"
    ? `- More complex contexts OK (expressing opinions, describing experiences)
- Can use conditionals and some subjunctive
- More sophisticated vocabulary acceptable
Examples for B1: "Sou importante para todos.", "Tenho participado das reuniões.", "Estou considerando a proposta."`
    : ""
}

Return ONLY valid JSON (no markdown):
{
  "presente": "complete sentence with verb form",
  "preteritoPerfeito": "complete sentence with verb form",
  "preteritoImperfeito": "complete sentence with verb form",
  "futuroDoPresente": "complete sentence with verb form",
  "futuroDoPreterito": "complete sentence with verb form",
  "presenteDoSubjuntivo": "complete sentence with verb form",
  "preteritoImperfeitoDoSubjuntivo": "complete sentence with verb form",
  "futuroDoSubjuntivo": "complete sentence with verb form",
  "imperativo": "complete sentence with verb form",
  "gerundioParticipio": "complete sentence with verb form"
}`;

    const responseText = await this.callAPI(prompt, systemPrompt);
    try {
      // Try to extract JSON from markdown if present
      const jsonMatch = responseText.match(/```json\n([\s\S]*?)\n```/);
      const jsonText = jsonMatch ? jsonMatch[1] : responseText;

      const response = JSON.parse(jsonText.trim());

      if (!response || typeof response !== "object") {
        throw new Error("Invalid response structure from Claude");
      }
      return response;
    } catch (error) {
      if (error instanceof SyntaxError) {
        throw new Error(
          `Failed to parse Claude response as JSON: ${responseText.substring(0, 200)}`,
        );
      }
      throw error;
    }
  }

  /**
   * Regenerates sentences and updates verb object in-memory (OLD METHOD)
   * This is kept for backward compatibility but NOT recommended in new pipeline
   * @deprecated Use regenerateSentencesToSourceFiles() instead
   */
  async regenerateSentences(verb: IntermediateVerb, issues: Issue[]): Promise<void> {
    const systemPrompt = `You are an expert Brazilian Portuguese linguist. Return ONLY valid JSON with no markdown formatting.`;

    // Build Sonnet-specific critical constraints section if using Sonnet
    const criticalConstraintsSection =
      this.modelType === "sonnet"
        ? `

CRITICAL CONSTRAINTS (you violated these before):
- Minimum 7 words, ideal 7-15 words
- Must be natural and conversational
- Must demonstrate the verb form clearly
- Avoid overly simple constructions like "Eu sou feliz" (only 3 words!)

Previous attempt was rejected for: ${issues.map((i) => i.message).join("; ")}
`
        : "";

    if (this.debug && this.modelType === "sonnet") {
      console.log("[DEBUG] Adding Sonnet-specific critical constraints to prompt");
    }

    const prompt = `Generate corrected sentence templates that fix the reported issues:

Verb: ${verb.infinitive} (${verb.translation})
CEFR Level: ${verb.cefrLevel}
Reflexive: ${verb.isReflexive || false}

PREVIOUS SENTENCES (HAD ERRORS):
${JSON.stringify(verb.sentenceTemplates, null, 2)}

VALIDATION FEEDBACK (MUST FIX ALL ERROR-LEVEL ISSUES):
${issues.map((i) => `- [${i.field}] ${i.severity === "error" ? "❌" : "⚠️"} ${i.message}`).join("\n")}${criticalConstraintsSection}

CRITICAL INSTRUCTIONS - READ CAREFULLY:

1. For ERROR-level issues (❌), you MUST fix or change the sentence:
   - If error says "missing [word]" → ADD that word to the sentence
   - If error says "incorrect [word]" → REPLACE that word in the sentence
   - If error says "too advanced/complex" → SIMPLIFY the sentence (use simpler words/structure)
   - If error says "incomplete" → COMPLETE the sentence

2. The output MUST be DIFFERENT from the input when there are errors
   - Check: Did you actually change something?
   - If your output matches the input exactly, you FAILED

3. Warning-level issues (⚠️) are optional to address

4. DO NOT return the same sentence if it has ERROR-level issues

Requirements for ALL templates:
- Use "____" (4 underscores) as placeholder for conjugation
- Templates must work with ANY grammatical person (no "Eu", "Ele", etc.)
- 7-15 words per sentence
- Natural, contextually appropriate for CEFR ${verb.cefrLevel}
- For reflexive verbs, placeholder includes reflexive pronoun

CEFR ${verb.cefrLevel} Guidelines:
${
  verb.cefrLevel === "A1"
    ? `- Use simple, concrete contexts (daily activities, basic emotions, common situations)
- Avoid complex grammatical structures (conditionals with subjunctive, causal constructions)
- Use common, everyday vocabulary
- Keep sentences straightforward and direct
Examples for A1: "____ feliz hoje.", "____ ao mercado.", "____ cansado agora."`
    : ""
}
${
  verb.cefrLevel === "A2"
    ? `- Use familiar contexts (work, family, shopping, local area)
- Simple conditionals OK, but avoid nested clauses
- Vocabulary can be slightly more varied
Examples for A2: "____ professor na escola.", "____ viajar amanhã.", "____ estudando muito."`
    : ""
}
${
  verb.cefrLevel === "B1"
    ? `- More complex contexts OK (expressing opinions, describing experiences)
- Can use conditionals and some subjunctive
- More sophisticated vocabulary acceptable
Examples for B1: "____ importante para todos.", "____ participado das reuniões.", "____ considerando a proposta."`
    : ""
}

Return ONLY valid JSON (no markdown):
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

    const responseText = await this.callAPI(prompt, systemPrompt);
    try {
      // Try to extract JSON from markdown if present
      const jsonMatch = responseText.match(/```json\n([\s\S]*?)\n```/);
      const jsonText = jsonMatch ? jsonMatch[1] : responseText;

      const response = JSON.parse(jsonText.trim());

      if (!response || typeof response !== "object") {
        throw new Error("Invalid response structure from Claude");
      }
      verb.sentenceTemplates = response;
    } catch (error) {
      if (error instanceof SyntaxError) {
        throw new Error(
          `Failed to parse Claude response as JSON: ${responseText.substring(0, 200)}`,
        );
      }
      throw error;
    }
  }

  /**
   * Regenerates sentences for multiple verbs in a single API call (batch processing)
   * More efficient than calling regenerateSentencesToSourceFiles() individually
   * Uses two-step process: generate complete sentences, then replace verb with blank
   *
   * @param verbs Array of verbs to process (recommended batch size: 5-10)
   * @param issuesMap Map of verb infinitive to their validation issues
   * @returns Map of verb infinitive to number of sentences updated
   */
  async regenerateSentencesBatch(
    verbs: IntermediateVerb[],
    issuesMap: Map<string, Issue[]>,
  ): Promise<Map<string, number>> {
    const systemPrompt = `You are an expert Brazilian Portuguese linguist. Return ONLY valid JSON with no markdown formatting.`;

    // Build Sonnet-specific critical constraints section if using Sonnet
    const criticalConstraintsSection =
      this.modelType === "sonnet"
        ? `

CRITICAL CONSTRAINTS (you violated these before):
- Minimum 7 words, ideal 7-15 words
- Must be natural and conversational
- Must demonstrate the verb form clearly
- Avoid overly simple constructions like "Eu sou feliz" (only 3 words!)
`
        : "";

    if (this.debug && this.modelType === "sonnet") {
      console.log(
        `[DEBUG] Adding Sonnet-specific critical constraints for batch of ${verbs.length} verbs`,
      );
    }

    // Build prompt for all verbs in batch
    const verbSections = verbs
      .map((verb, index) => {
        const issues = issuesMap.get(verb.infinitive) || [];

        // Get verb forms for each tense (use "eu" person)
        const verbForms: Record<string, string> = {};
        for (const [tense, conjugations] of Object.entries(verb.conjugations)) {
          const form = conjugations["eu"] || conjugations["voce_ele_ela"];
          if (form && form !== "-") {
            verbForms[tense] = form;
          }
        }

        return `
VERB ${index + 1}: ${verb.infinitive} (${verb.translation})
CEFR Level: ${verb.cefrLevel}
Reflexive: ${verb.isReflexive || false}

VERB FORMS TO USE (use "eu" person conjugations):
${Object.entries(verbForms)
  .map(([tense, form]) => `${tense}: "${form}"`)
  .join("\n")}

PREVIOUS SENTENCES (HAD ERRORS):
${JSON.stringify(verb.sentenceTemplates, null, 2)}

VALIDATION FEEDBACK:
${issues.map((i) => `- [${i.field}] ${i.severity === "error" ? "❌" : "⚠️"} ${i.message}`).join("\n")}`;
      })
      .join("\n\n---\n");

    const prompt = `Generate corrected COMPLETE sentences for ${verbs.length} verbs.
${verbSections}${criticalConstraintsSection}

CRITICAL INSTRUCTIONS:
1. Generate COMPLETE sentences (NOT templates with blanks)
   - Use the exact verb forms provided above (e.g., use "estou" for presente, not "____")
   - The sentence should be complete and grammatically correct
2. For ERROR-level issues (❌), you MUST fix or change the sentence
3. The output MUST be DIFFERENT from the input when there are errors
4. Warning-level issues (⚠️) should be addressed when possible

Requirements for ALL sentences:
- Use the EXACT verb form provided for each tense
- Sentences must work with the "eu" person (first person singular)
- 7-15 words per sentence
- Natural, contextually appropriate for each verb's CEFR level
- For reflexive verbs, include reflexive pronoun (me)

Return ONLY valid JSON (no markdown) with verb infinitives as keys:
{
  "${verbs[0].infinitive}": {
    "presente": "complete sentence with verb form",
    "preteritoPerfeito": "complete sentence with verb form",
    "preteritoImperfeito": "complete sentence with verb form",
    "futuroDoPresente": "complete sentence with verb form",
    "futuroDoPreterito": "complete sentence with verb form",
    "presenteDoSubjuntivo": "complete sentence with verb form",
    "preteritoImperfeitoDoSubjuntivo": "complete sentence with verb form",
    "futuroDoSubjuntivo": "complete sentence with verb form",
    "imperativo": "complete sentence with verb form",
    "gerundioParticipio": "complete sentence with verb form"
  }${
    verbs.length > 1
      ? `,
  "${verbs[1].infinitive}": { ... }`
      : ""
  }
}`;

    const responseText = await this.callAPI(prompt, systemPrompt);

    let parsedResponse: Record<string, Record<string, string>>;
    try {
      // Try to extract JSON from markdown if present
      const jsonMatch = responseText.match(/```json\n([\s\S]*?)\n```/);
      const jsonText = jsonMatch ? jsonMatch[1] : responseText;

      parsedResponse = JSON.parse(jsonText.trim());

      if (!parsedResponse || typeof parsedResponse !== "object") {
        throw new Error("Invalid response structure from Claude");
      }
    } catch (error) {
      if (error instanceof SyntaxError) {
        throw new Error(
          `Failed to parse Claude batch response as JSON: ${responseText.substring(0, 200)}`,
        );
      }
      throw error;
    }

    // Process each verb: replace verb with blank and write to source files
    const updateCounts = new Map<string, number>();

    for (const verb of verbs) {
      const completeSentences = parsedResponse[verb.infinitive];

      if (!completeSentences) {
        if (this.debug) {
          console.log(`[DEBUG] No sentences returned for ${verb.infinitive} in batch response`);
        }
        updateCounts.set(verb.infinitive, 0);
        continue;
      }

      // Process each complete sentence: replace verb with blank
      let updatedCount = 0;
      for (const [tense, sentence] of Object.entries(completeSentences)) {
        try {
          // Get the verb form for this tense (use "eu" person as reference)
          const tenseConjugations = verb.conjugations[tense];
          if (!tenseConjugations) {
            if (this.debug) {
              console.log(`[DEBUG] No conjugations for ${verb.infinitive}/${tense}`);
            }
            continue;
          }

          // Use "eu" form as the reference form
          const verbForm = tenseConjugations["eu"] || tenseConjugations["voce_ele_ela"];
          if (!verbForm || verbForm === "-") {
            if (this.debug) {
              console.log(`[DEBUG] No valid verb form for ${verb.infinitive}/${tense}`);
            }
            continue;
          }

          // Step 1: Replace verb with blank using deterministic replacement
          const { template, metadata } = extractAndReplaceVerb(sentence, verbForm);

          // Step 2: Validate verb placement
          validateVerbPlacement(template, metadata, {
            minWordCount: 7,
          });

          // Step 3: Write to source files with full metadata
          await this.updateSentenceSourceFile(
            verb.infinitive,
            tense,
            template,
            verb.cefrLevel || "A1",
            verbForm,
            {
              verbPosition: metadata.verbPosition,
              wordCount: metadata.wordCount,
              triggerWord: metadata.triggerWord,
              clausePosition: metadata.clausePosition,
            },
          );
          updatedCount++;
        } catch (error) {
          if (this.debug) {
            const errorMsg = error instanceof Error ? error.message : String(error);
            console.log(`[DEBUG] Failed to update ${verb.infinitive}-${tense}: ${errorMsg}`);
          }
        }
      }

      updateCounts.set(verb.infinitive, updatedCount);
    }

    return updateCounts;
  }
}
