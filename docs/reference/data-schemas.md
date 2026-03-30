# Data Schemas

> JSON shapes for Lemma, Form, Sentence, and Preset objects used throughout the data pipeline.

---

## Primary Output: `app-data.json`

The production app bundle consumed by the iOS app (~7MB).

```json
{
  "version": "2.0",
  "metadata": {
    "generated": "ISO-8601 timestamp",
    "verbCount": 173,
    "formCount": 12283,
    "sentenceCount": 4487,
    "presetCount": 12
  },
  "lemmas": [...],      // Array of verb lemmas
  "forms": [...],       // Array of conjugated forms
  "sentences": [...],   // Array of sentence templates
  "presets": [...],     // Array of CEFR learning presets
  "index": {            // Lookup indexes
    "formsByCefr": {},
    "formsByLemma": {},
    "sentencesByForm": {}
  }
}
```

---

## Lemma (Verb)

```json
{
  "id": "ser",
  "frequencyRank": 1,
  "transitivity": "linking"  // or "transitive"
}
```

**Transitivity distribution:**
- Transitive: 169 verbs
- Linking: 4 verbs (ser, estar, ficar, parecer)

### Source file: `source/lemmas/*.json`
```json
{
  "id": "abrir",
  "frequencyRank": 24,
  "transitivity": "transitive",
  "regencia": ["—"]  // Prepositions; "—" = direct object
}
```

---

## Form (Conjugation)

```json
{
  "id": "ser-presente-1s",
  "lemma": "ser",
  "tense": "presente",
  "person": "1s",
  "form": "sou",
  "cefrLevel": "A1"
}
```

**Form ID pattern:** `{lemma}-{tense}-{person}`

### Source file: `source/conjugations/*.json`
```json
{
  "lemma": "abrir",
  "tenses": {
    "presente": {
      "1s": "abro", "3s": "abre", "1p": "abrimos", "3p": "abrem"
    },
    // ... other tenses
  }
}
```

---

## Sentence Template

```json
{
  "id": "abrir-futuro-composto-todas-001",
  "template": "____ todas as janelas até amanha.",
  "blanks": [
    {
      "position": 1,
      "type": "form",
      "valid": [
        { "lemma": "abrir", "tense": "futuro-composto" }
      ]
    }
  ],
  "vocabLevel": "B1"
}
```

**Sentence ID pattern:** `{lemma}-{tense}-{context}-{sequence}`

### Source file: `source/sentences/*.json`
```json
{
  "id": "abrir-futuro-composto-todas-001",
  "template": "____ todas as janelas ate amanha.",
  "blanks": [{ "position": 1, "type": "form", "valid": [...] }],
  "vocabLevel": "B1",
  "metadata": {
    "generatedFrom": "llm-generation",
    "originalTense": "futuro-composto",
    "lemma": "abrir",
    "form": "terei aberto"
  }
}
```

---

## Preset (Learning Level)

```json
{
  "id": "a1-level-1",
  "name": "A1 - level 1",
  "tenses": ["presente"],
  "verbs": ["estar", "falar", "ir", ...],
  "persons": null  // null = all persons
}
```

---

## Tense Definition

### Source file: `source/tenses/*.json`
```json
{
  "id": "presente",
  "name": "Presente do Indicativo",
  "baseCefrLevel": "A1"
}
```
