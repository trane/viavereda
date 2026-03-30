# Vocabulary Taxonomy System Design

## Executive Summary

The current vocabulary data uses a "context" field that conflates multiple purposes: semantic domains, definitions, usage glosses, and Portuguese translations. This document proposes a systematic taxonomy for categorizing vocabulary that separates these concerns, ensuring consistent, pedagogically useful categorization across 7000+ vocabulary items.

---

## 1. Current State Analysis

### 1.1 The Context Field Today

The `context` field in `vocabulary.json` contains **377 unique values** with wildly inconsistent content types:

| Problem Type | Example | Why It's Wrong |
|--------------|---------|----------------|
| **Definition as context** | `"physically reach or arrive at a place/object"` for "alcançar" | This is a gloss, not a category |
| **Portuguese definition** | `"fazer fundear"` for "ancorar" | Wrong language, also a gloss |
| **Grammar annotation** | `"perceber (transitive)"`, `"intransitive (ability to perceive)"` | Grammar info, not semantic domain |
| **Overly generic** | `"general"` (12 occurrences) | Provides no pedagogical value |
| **Inconsistent localization** | `"governo"` vs `"government"` | Portuguese vs English |
| **Parenthetical definitions** | `"(suspeitar)"`, `"(ter medo de)"` | Portuguese glosses in parens |
| **Compound descriptions** | `"organization/secretly entering a group"` | Definition masquerading as category |

### 1.2 Good Examples (Minority)

Some existing contexts work well:

| Word | Context | Why It Works |
|------|---------|--------------|
| `titular` | `sport`, `finance`, `media` | Clear semantic domains |
| `quadra` | `basketball`, `distance/neighborhood` | Domain + register info |
| `garrafão` | `winemaking`, `basketball` | Two distinct domains |
| `polvilho` | `cooking` | Single clear domain |

### 1.3 Frequency Distribution

Top 10 current context values:
1. `sport` (19)
2. `olympics` (14)
3. `general` (12) -- problematic
4. `basketball` (7)
5. `sports` (7) -- duplicate of `sport`
6. `botany` (4)
7. `computing` (4)
8. `cooking` (4)
9. `medicine` (4)
10. `business` (3)

**Key observation:** Sports vocabulary dominates because the source CSV was built from Olympics/basketball content. A comprehensive taxonomy must cover everyday vocabulary too.

---

## 2. Industry Research

### 2.1 How Duolingo Organizes Vocabulary

Duolingo uses **thematic modules** organized by:
- **Life domains:** Family, Food, Travel, Shopping, Work
- **Functional topics:** Greetings, Directions, Emergencies
- **Grammar contexts:** Present tense, Past tense (implicit vocabulary grouping)
- **Progressive difficulty:** Words introduced gradually within themes

Key insight: Duolingo teaches vocabulary **in context of usage scenarios**, not as isolated semantic categories.

### 2.2 How Babbel Organizes Vocabulary

Babbel uses a **Course > Topic > Lesson** hierarchy:
- **Courses:** Newcomer (A1), Beginner (A2), Intermediate (B1), Upper Intermediate (B2)
- **Topics:** Business meetings, Travel, Culture, Dialects
- **Lessons:** Specific conversational scenarios

Key insight: Babbel's 150+ linguists design **unique curricula per language**, not translated generic content.

### 2.3 CEFR Topic Guidelines

The Common European Framework defines topics by proficiency level:

| Level | Typical Topics |
|-------|---------------|
| A1 | Personal details, family, shopping, local geography, employment |
| A2 | Daily routines, food, health, weather, directions |
| B1 | Work, school, leisure, travel, current events |
| B2 | Culture, politics, media, social issues, abstract concepts |
| C1/C2 | Academic, technical, nuanced expression |

### 2.4 WordNet Domains

The WordNet Domains project annotates 117,000+ synsets with ~200 domain labels:
- Hierarchical structure (e.g., SPORT > BALL_GAMES > BASKETBALL)
- Labels like: POLITICS, ECONOMY, MEDICINE, LAW, MUSIC, FOOD
- Designed for computational linguistics, not pedagogy

### 2.5 Key Research Findings

**Semantic vs. Thematic Grouping:**
Research shows vocabulary is better retained when taught in **thematic clusters** (rain/umbrella) rather than purely **taxonomic categories** (rain/snow/hail). Context of use matters more than semantic similarity.

**Polysemous Words:**
Studies recommend teaching the **core meaning first**, then extending to periphery meanings. Schema-based instruction (showing how meanings relate) outperforms translation-based instruction for long-term retention.

---

## 3. Proposed Taxonomy

### 3.1 Design Principles

1. **Domains are usage contexts, not definitions** -- Where/when would you encounter this word?
2. **Mutually exclusive categories** -- A meaning belongs to ONE domain (no "sport/business")
3. **Hierarchical structure** -- Allows both broad and specific categorization
4. **English-only labels** -- Localize at display time, not storage time
5. **Pedagogically relevant** -- Categories should help learners, not just classify linguistically
6. **Extensible** -- Easy to add new domains without restructuring

### 3.2 Proposed Domain Hierarchy

```
DOMAIN (Level 1)
├── TOPIC (Level 2)
│   └── SUBTOPIC (Level 3, optional)
```

**Core Domains (18 top-level):**

| Domain | Topics | Example Words |
|--------|--------|---------------|
| **daily_life** | home, routines, clothing, personal_care | edredom, necessaire, escova |
| **food_drink** | cooking, ingredients, dining, beverages | polvilho, goma, tender |
| **body_health** | anatomy, medical, wellness, emotions | coriza, pavor, tremores |
| **family_social** | relationships, celebrations, communication | festejos, interesseiras |
| **travel** | transportation, navigation, accommodation | roteiro, caravelas, guichê |
| **work** | business, office, professions, employment | titular, recrutada, licenciatura |
| **education** | school, learning, academia | rascunho, amadores |
| **money_commerce** | finance, shopping, transactions | banco, capital |
| **nature** | plants, animals, weather, geography | riacho, raiz, cal |
| **sports** | basketball, football, olympics, fitness | povô, garrafão, rebote |
| **arts_entertainment** | film, music, literature, games | roteiro, curta-metragem |
| **technology** | computing, devices, digital | software, aplicativo |
| **law_government** | legal, political, administrative | processar, outorgar, refém |
| **military** | warfare, weapons, strategy | derrotar, represália |
| **religion_philosophy** | faith, ethics, abstract_concepts | lema, louvável |
| **science** | physics, chemistry, biology | espessura, infiltrar |
| **construction** | building, materials, tools | cal, biombo, beliche |
| **maritime** | nautical, fishing, boats | ancorar, caravelas |

### 3.3 The "general" Problem

**Never use "general" as a category.** If a word seems "general," ask:
- What's the **most common usage scenario**? Use that domain.
- Is it truly domain-agnostic? Use `daily_life` as the catch-all for everyday vocabulary.
- Is it abstract/figurative? Use `figurative` as a secondary marker (see 3.4).

### 3.4 Handling Figurative/Metaphorical Usage

Some words have both literal and figurative meanings:

| Word | Literal | Figurative |
|------|---------|------------|
| `ancorar` | "to anchor" (maritime) | "to base/ground" (abstract) |
| `acorrentado` | "chained" (physical) | "subjugated" (metaphorical) |
| `infiltrar` | "to seep in" (physics) | "to infiltrate" (espionage) |

**Proposal:** Add a `register` field separate from `domain`:

```json
{
  "domain": "maritime",
  "register": "literal"
}
// vs
{
  "domain": "business",
  "register": "figurative"
}
```

**Register values:** `literal`, `figurative`, `idiomatic`, `slang`, `formal`, `informal`

### 3.5 Full Data Model Change

**Current structure:**
```json
{
  "english": "to anchor",
  "context": "fazer fundear",  // WRONG
  "examples": [...]
}
```

**Proposed structure:**
```json
{
  "english": "to anchor",
  "domain": "maritime",
  "subdomain": "nautical",      // optional
  "register": "literal",        // optional
  "examples": [...]
}
```

**Benefits:**
- Clear separation of concerns
- Queryable categories for learning paths
- No confusion between definitions and domains
- Supports future features (domain-based practice, vocab lists by topic)

---

## 4. LLM-Assisted Categorization

### 4.1 Why LLMs?

With 7000+ vocabulary items across 345 words with multiple meanings, manual categorization is impractical. LLMs can:
1. **Classify existing vocabulary** into the new taxonomy
2. **Detect inconsistencies** in current data
3. **Generate missing categories** for new words
4. **Maintain consistency** across the dataset

### 4.2 Prompt Strategy: Structured Classification

**Effective prompt pattern:**

```
You are categorizing Portuguese vocabulary for a language learning app.

Given a word and its English translation, assign ONE domain from this list:
[LIST OF 18 DOMAINS WITH DESCRIPTIONS]

Rules:
- Choose the MOST COMMON usage context in Brazilian Portuguese
- If the word is used in multiple domains, pick the one a beginner would encounter first
- Never use "general" - pick the most specific applicable domain
- For polysemous words, each MEANING gets its own domain

Word: ancorar
English: to anchor
Current context (ignore if wrong): "fazer fundear"

Respond with JSON:
{
  "domain": "maritime",
  "subdomain": "nautical",
  "register": "literal",
  "reasoning": "Primary meaning is nautical anchoring of boats"
}
```

### 4.3 Handling Polysemy

For words with multiple meanings, classify **each meaning independently**:

```json
{
  "word": "banco",
  "meanings": [
    {
      "english": "bank",
      "domain": "money_commerce",
      "subdomain": "finance"
    },
    {
      "english": "bench",
      "domain": "daily_life",
      "subdomain": "furniture"
    },
    {
      "english": "school (of fish)",
      "domain": "nature",
      "subdomain": "animals"
    }
  ]
}
```

### 4.4 Quality Assurance with LLMs

**Two-pass approach:**

1. **Classification pass:** LLM assigns domains to all vocabulary
2. **Validation pass:** Different LLM (or same with different prompt) reviews classifications
3. **Human review:** Flag items where passes disagree for manual review

**Validation prompt:**

```
Review this vocabulary classification. Is the domain appropriate?

Word: ancorar
English: to base/ground
Assigned domain: business
Assigned register: figurative

Options:
- APPROVE: Classification is correct
- SUGGEST: Better domain would be [X] because [Y]
- FLAG: Needs human review because [Z]
```

### 4.5 Batch Processing Strategy

```
Process vocabulary in batches of 50 words:
1. Send batch with full taxonomy + examples
2. LLM returns classifications as JSON array
3. Validate JSON structure
4. Run validation pass on classifications
5. Write to intermediate file (allows resume on failure)
6. Continue to next batch
```

**Token efficiency:** Include taxonomy definition once per batch, not per word.

---

## 5. Localization Strategy

### 5.1 Current Problem

Contexts appear in both languages inconsistently:
- `"governo"` (Portuguese)
- `"government"` (English)
- `"sports (basketball)"` (English with parenthetical)

### 5.2 Proposed Solution: English Canonical, Localize at Display

**Storage:** All domains in English (machine-readable identifiers)
```json
{
  "domain": "sports",
  "subdomain": "basketball"
}
```

**Display:** Localize via lookup table at runtime
```swift
let localizedDomain = DomainLocalizer.localize(domain: "sports", locale: .portuguese)
// Returns: "esportes"
```

**Benefits:**
- Single source of truth in code
- Easy to add new languages
- No translation drift in data files
- Queryable without language-specific handling

### 5.3 Localization File Structure

```json
// domain-labels-en.json
{
  "sports": "Sports",
  "sports.basketball": "Basketball",
  "sports.football": "Soccer",
  "food_drink": "Food & Drink",
  "food_drink.cooking": "Cooking"
}

// domain-labels-pt.json
{
  "sports": "Esportes",
  "sports.basketball": "Basquete",
  "sports.football": "Futebol",
  "food_drink": "Comida e Bebida",
  "food_drink.cooking": "Culinaria"
}
```

---

## 6. Migration Plan

### 6.1 Phase 1: Taxonomy Definition (Week 1)

1. Finalize the 18 top-level domains
2. Define 2-3 subdomains per domain
3. Create lookup tables (domain -> description)
4. Write validation logic for allowed values

**Deliverables:**
- `scripts/lib/vocabulary-taxonomy.ts` -- domain definitions + validation
- `docs/reference/vocabulary-domains.md` -- human-readable domain guide

### 6.2 Phase 2: LLM Classification (Week 2-3)

1. Build classification prompt with full taxonomy
2. Process existing 345 words (500+ meanings)
3. Run validation pass
4. Human review of flagged items (~10% expected)

**Deliverables:**
- `scripts/classify-vocabulary.ts` -- classification pipeline
- `data/vocabulary-classified.jsonl` -- intermediate output
- `data/classification-review.json` -- items needing human review

### 6.3 Phase 3: Data Model Migration (Week 3)

1. Update `VocabMeaning` Swift model:
   ```swift
   struct VocabMeaning {
     let english: String
     let domain: String
     let subdomain: String?
     let register: String?
     let examples: [String]
     let cefr: CEFRLevel
   }
   ```
2. Update `vocabulary.json` schema
3. Migrate existing data to new format
4. Update iOS loaders/views

**Deliverables:**
- Updated `VocabCard.swift`
- Updated `VocabCardLoader.swift`
- Updated `convert-vocab-jsonl.ts`
- Migration script for existing data

### 6.4 Phase 4: Pipeline Integration (Week 4)

1. Update `llm-enrichment.ts` prompts to generate domains
2. Update validation to require valid domain values
3. Add domain filtering to practice mode (future feature)

**Deliverables:**
- Updated vocabulary pipeline
- Domain-based practice filtering (optional)

---

## 7. Quality Assurance

### 7.1 Automated Validation

```typescript
// In vocabulary-types.ts
const VALID_DOMAINS = new Set([
  'daily_life', 'food_drink', 'body_health', /* ... */
]);

function validateDomain(meaning: VocabMeaning): ValidationResult {
  if (!VALID_DOMAINS.has(meaning.domain)) {
    return { valid: false, error: `Invalid domain: ${meaning.domain}` };
  }
  // Subdomain validation if present
  if (meaning.subdomain && !isValidSubdomain(meaning.domain, meaning.subdomain)) {
    return { valid: false, error: `Invalid subdomain for ${meaning.domain}` };
  }
  return { valid: true };
}
```

### 7.2 Coverage Metrics

Track:
- % of meanings with domains assigned
- Distribution across domains (flag if >50% in one domain)
- Subdomain coverage per domain
- Register distribution

### 7.3 Periodic Audit

Monthly review of:
- Newly added vocabulary classifications
- User feedback on confusing categories
- LLM classification drift over time

---

## 8. Open Questions

### 8.1 Taxonomy Design

1. **How many top-level domains?** 18 proposed, but could be 12-25. More = precision, fewer = simplicity.

2. **Should we distinguish synonyms in domain?** e.g., `sport` vs `sports` -- standardize on singular or plural?

3. **Cultural categories?** Should we have `brazilian_culture` as a domain for uniquely Brazilian concepts (festejos, ufanismo)?

### 8.2 Implementation

4. **Where does classification run?** In vocabulary pipeline, or separate script?

5. **How do we handle pipeline failures?** If LLM misclassifies, do we retry or flag for review?

6. **Incremental vs. batch?** Classify new words incrementally, or re-run full classification periodically?

### 8.3 UX Impact

7. **Should domains be visible to users?** As filter options? As card labels?

8. **Domain-based learning paths?** "Learn travel vocabulary" as a feature?

9. **How do we explain domains?** User-facing names vs. internal identifiers?

---

## 9. References

### Industry Sources
- [Duolingo Vocabulary Organization](https://www.gradding.com/blog/duolingo/vocabulary-list)
- [Babbel Method](https://www.babbel.com/the-babbel-method)
- [LanGeek CEFR Vocabulary](https://langeek.co/en/vocab/level-based)
- [Oxford Learner's Dictionaries CEFR](https://www.oxfordlearnersdictionaries.com/us/about/wordlists/cefr)

### Academic/Technical Sources
- [WordNet](https://wordnet.princeton.edu/)
- [WordNet Domains](https://grokipedia.com/page/semantic_domain)
- [CEFR Reference](https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions)
- [Semantic and Thematic List Learning (CATESOL Journal)](https://files.eric.ed.gov/fulltext/EJ1111893.pdf)

### Polysemy and Pedagogy
- [Addressing polysemy in translation pedagogy](https://sfleducation.springeropen.com/articles/10.1186/s40862-025-00328-x)
- [Teaching Polysemy in English Vocabulary (Academia.edu)](https://www.academia.edu/109928581/Teaching_Polysemy_in_English_Vocabulary_to_Adult_ESL_Learners_An_Experimental_Study)
- [Similarity-Based Approach to Teaching Polysemy](https://www.researchgate.net/publication/345786341)

### LLM Classification
- [LLM Classification Best Practices (Medium)](https://medium.com/@kangjunong1/llm-classification-tasks-best-practices-youve-never-heard-of-7157ac7a4154)
- [Data Labeling for Fine-tuning LLMs](https://www.gdsonline.tech/data-labeling-for-fine-tuning-llms/)
- [Unsupervised Text Classification with LLMs](https://www.striveworks.com/blog/unsupervised-text-classification-how-to-use-llms-to-categorize-natural-language-data)

---

*Document created: 2026-01-20*
*Status: Draft for review*
*Author: Claude (AI-assisted research and design)*
*Related: vocabulary-pipeline-v2.md, data-schemas.md*
