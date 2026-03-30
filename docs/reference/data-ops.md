# Data Operations

> File sizes, directory structure, and pipeline information for the data build system.

---

## Quick Stats (Production)

| Metric | Count |
|--------|-------|
| Verbs (lemmas) | 173 |
| Conjugated forms | 12,283 |
| Sentence templates | 4,487 |
| CEFR presets | 12 |
| Tenses | 18 |
| Persons | 4 (1s, 3s, 1p, 3p) |

---

## File Size Reference

| File | Size | Purpose |
|------|------|---------|
| `app-data.json` | ~7MB | Production |
| `app-data-sampled.json` | ~1.6MB | Test builds |
| `intermediate-verbs-complete.json` | ~581KB | Pipeline intermediate |
| `quality-report.json` | ~185KB | Analysis |
| `pt_1000verbs.csv` | ~753KB | Source verbs |
| `cefr_presets.json` | ~7KB | CEFR definitions |

**Rule:** Never read files >100KB during normal agent work. Use data-summary.md index instead.

---

## Sampled Dataset

`app-data-sampled.json` (~1.6MB) - Reduced dataset for test builds (~77% smaller).

| Metric | Sampled | Full | Reduction |
|--------|---------|------|-----------|
| Verbs | 40 | 173 | 77% |
| Forms | 2,840 | 12,283 | 77% |
| Sentences | 1,063 | 4,487 | 76% |

**Sampling strategy:** 10 verbs from each conjugation pattern (-ar, -er, -ir, irregular).

---

## Directory Structure

```
data/
├── app-data.json              # Production app bundle (~7MB)
├── app-data-sampled.json      # Test build bundle (~1.6MB)
│
├── source/                    # Source of truth (version controlled)
│   ├── lemmas/                # 173 files - verb metadata
│   ├── conjugations/          # 173 files - conjugation tables
│   ├── sentences/             # 4,487 files - sentence templates
│   ├── tenses/                # 11 files - tense definitions
│   └── regencia-production.json
│
├── derived/                   # Generated from source
│   ├── conjugations-expanded/ # With compound tenses added
│   └── forms/                 # Flattened form arrays
│
├── intermediate/
│   └── intermediate-verbs-complete.json  # 150 verbs (~581KB)
│
├── analysis/
│   └── quality-report.json    # Sentence quality metrics (~185KB)
│
├── sources/                   # External data (cached)
│   ├── cefr_presets.json      # CEFR progression definitions
│   └── pt_1000verbs.csv       # 1,019 verb source list (~753KB)
│
└── cache/                     # HTML cache from conjugacao.com.br
    └── verbo-*.html           # 152 cached verb pages
```

---

## Common Agent Queries

### "How many verbs are in the dataset?"
173 verbs (lemmas) in production, 40 in sampled.

### "What tenses are covered?"
18 tenses: 9 simple (presente, preterito-perfeito, etc.) + 9 compound/continuous.

### "What persons are conjugated?"
4 persons: 1s (eu), 3s (voce/ele/ela), 1p (nos), 3p (eles/elas).
