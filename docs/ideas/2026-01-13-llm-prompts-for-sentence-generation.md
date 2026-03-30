# LLM Prompts for Sentence Generation

*Captured from plan-gaps.md review on 2026-01-13*

## Status

**Idea** - For future discussion and planning.

## Origin

From `docs/plans/2025-12-31-corpus-guided-prompting-design.md` (now archived).

## Concept

Enhancements to LLM prompting for generating Portuguese learning sentences:

### 1. Full Prompt Template System with Trigger Word Rotation

- Structured templates that ensure variety in sentence generation
- Rotation through subjunctive triggers to avoid repetition
- Templates for different CEFR levels

### 2. Regencia Enforcement in Prompts

- Explicit instructions for correct prepositional government
- Examples of proper regencia for target verbs
- Validation rules in prompts

### 3. Cultural Theme Rotation System

- Rotating Brazilian/Portuguese cultural contexts
- Regional vocabulary and expressions
- Authentic scenarios (food, travel, daily life, etc.)

### 4. Verb Placement Variety Controls

- Instructions for varying verb position in sentences
- Avoiding formulaic sentence structures
- Natural language variation patterns

## What's Already Done

- Subjunctive trigger corpus exists (commit `d7d744c`)
- Basic prompts work for sentence generation

## Questions to Explore

- Which enhancement provides the most value?
- How to measure prompt quality improvements?
- Should prompts be versioned and A/B tested?
- Integration with local LLM vs. cloud LLM?

## Notes

_(Add discussion notes here in future sessions)_
