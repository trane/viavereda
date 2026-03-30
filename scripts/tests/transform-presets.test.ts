// scripts/tests/transform-presets.test.ts
import { describe, it } from "node:test";
import assert from "node:assert";
import {
  transformPresets,
  type SourcePreset,
  type OutputPreset,
} from "../lib/transform-presets.ts";

describe("transform-presets", () => {
  it("transforms preset name to kebab-case id", () => {
    const source: SourcePreset[] = [
      {
        preset: "A1 - level 1",
        tenses: ["Presente"],
        verbs: ["ser", "estar"],
      },
    ];

    const result = transformPresets(source);

    assert.strictEqual(result[0].id, "a1-level-1");
    assert.strictEqual(result[0].name, "A1 - level 1");
  });

  it("maps display tense names to IDs", () => {
    const source: SourcePreset[] = [
      {
        preset: "A1 - level 1",
        tenses: ["Presente", "Pretérito Perfeito"],
        verbs: ["ser"],
      },
    ];

    const result = transformPresets(source);

    assert.deepStrictEqual(result[0].tenses, ["presente", "preterito-perfeito"]);
  });

  it("preserves verbs array for A1/A2 presets", () => {
    const source: SourcePreset[] = [
      {
        preset: "A1 - level 1",
        tenses: ["Presente"],
        verbs: ["ser", "estar", "ter"],
      },
    ];

    const result = transformPresets(source);

    assert.deepStrictEqual(result[0].verbs, ["ser", "estar", "ter"]);
  });

  it("sets verbs to null for B1/B2 presets without verbs", () => {
    const source: SourcePreset[] = [
      {
        preset: "B1 - level 1",
        tenses: ["Presente"],
      },
    ];

    const result = transformPresets(source);

    assert.strictEqual(result[0].verbs, null);
  });

  it("sets persons to null for all presets", () => {
    const source: SourcePreset[] = [
      {
        preset: "A1 - level 1",
        tenses: ["Presente"],
        verbs: ["ser"],
      },
    ];

    const result = transformPresets(source);

    assert.strictEqual(result[0].persons, null);
  });

  it("throws error for unknown tense", () => {
    const source: SourcePreset[] = [
      {
        preset: "A1 - level 1",
        tenses: ["Unknown Tense"],
        verbs: ["ser"],
      },
    ];

    assert.throws(() => transformPresets(source), /Unknown tense/);
  });
});
