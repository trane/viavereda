# Domain Logic

> Tenses, CEFR levels, and preset progression for Portuguese verb conjugation curriculum.

---

## Tenses (18 total)

### Simple Tenses (9)

| ID | Portuguese Name | CEFR Base |
|----|----------------|-----------|
| `presente` | Presente do Indicativo | A1 |
| `preterito-perfeito` | Preterito Perfeito | A1 |
| `preterito-imperfeito` | Preterito Imperfeito | A2 |
| `futuro-do-presente` | Futuro do Presente | A2 |
| `futuro-do-preterito` | Futuro do Preterito | B1 |
| `presente-do-subjuntivo` | Presente do Subjuntivo | B1 |
| `preterito-imperfeito-do-subjuntivo` | Preterito Imperfeito do Subjuntivo | B1 |
| `futuro-do-subjuntivo` | Futuro do Subjuntivo | B2 |
| `imperativo` | Imperativo | A2 |

### Compound/Continuous Tenses (9)

| ID | Pattern |
|----|---------|
| `presente-continuo` | estar + gerund |
| `passado-continuo` | estava + gerund |
| `futuro-continuo` | estara + gerund |
| `presente-continuo-do-subjuntivo` | esteja + gerund |
| `passado-continuo-do-subjuntivo` | estivesse + gerund |
| `futuro-continuo-do-subjuntivo` | estiver + gerund |
| `preterito-perfeito-composto` | ter/haver + participle |
| `mais-que-perfeito-composto` | tinha + participle |
| `futuro-composto` | terei + participle |

### Forms per Tense

- Most tenses: 692 forms (173 verbs x 4 persons)
- Imperativo: 519 forms (no 1s person)

---

## Persons

4 persons conjugated: 1s (eu), 3s (voce/ele/ela), 1p (nos), 3p (eles/elas).

---

## CEFR Level Distribution

| Level | Forms | Percentage |
|-------|-------|------------|
| A1 | 1,750 | 14% |
| A2 | 3,334 | 27% |
| B1 | 3,587 | 29% |
| B2 | 3,028 | 25% |
| C1 | 584 | 5% |

**How difficulty is determined:** CEFR levels (A1-C1) assigned to forms based on tense complexity and verb frequency. Presets group verbs+tenses by proficiency level.

---

## Preset Progression

| Preset | Tenses | Verbs |
|--------|--------|-------|
| A1 - level 1 | 1 | 9 |
| A1 - level 2 | 2 | 24 |
| A1 - level 3 | 3 | 24 |
| A2 - level 1 | 4 | 40 |
| A2 - level 2 | 5 | 44 |
| A2 - level 3 | 7 | 50 |
| B1 - level 1 | 8 | all |
| B1 - level 2 | 10 | all |
| B1 - level 3 | 13 | all |
| B2 - level 1 | 17 | all |
| B2 - level 2 | 21 | all |
| B2 - level 3 | 25 | all |

**Note:** B1+ presets use "all verbs" (null in JSON means no verb filter).

---

## Sentence Structure

Templates with `____` blanks. Each blank has valid lemma+tense combinations. User fills in the correct conjugated form.

**Relationship between forms and sentences:** Each form (e.g., "ser-presente-1s" = "sou") can appear in multiple sentence templates. The `index.sentencesByForm` lookup maps form IDs to sentence IDs.
