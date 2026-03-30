# Corpus-Guided Sentence Regeneration System

*Captured from plan-gaps.md review on 2026-01-13*

## Status

**Idea** - For future discussion and planning.

## Origin

From `docs/plans/2025-12-31-corpus-guided-sentence-regeneration-design.md` (now archived).

## Concept

A comprehensive system for smart regeneration of Portuguese learning sentences that:

1. **Targets only problematic sentences** - Instead of regenerating entire batches, identify and fix specific sentences that have quality issues (missing triggers, wrong CEFR level, grammatical errors)

2. **Automated trigger word distribution balancing** - Ensure even coverage of subjunctive triggers, regencia patterns, and other linguistic features across the sentence corpus

3. **Full corpus-guided regeneration integration** - Use analysis of existing high-quality sentences to guide generation of new ones

## Related Implemented Work

The underlying infrastructure exists:
- Deterministic blank replacement system
- Sentence quality analysis system
- Subjunctive trigger corpus

This idea focuses on the **integration layer** that would orchestrate these components for smart, targeted regeneration.

## Questions to Explore

- What metrics define a "problematic" sentence?
- How should trigger distribution be balanced?
- Should regeneration be manual or automated?
- What's the ROI vs. manual curation?

## Notes

_(Add discussion notes here in future sessions)_
