// scripts/tests/lib/regencia-updater.test.ts
import { describe, test, beforeEach, afterEach } from "node:test";
import assert from "node:assert";
import { mkdirSync, writeFileSync, readFileSync, rmSync } from "node:fs";
import { updateLemmaFiles } from "../../lib/regencia-updater.ts";

describe("updateLemmaFiles", () => {
  const testLemmasDir = "Data/source/lemmas-test";
  const testProdFile = "Data/source/regencia-production-test.json";

  beforeEach(() => {
    mkdirSync(testLemmasDir, { recursive: true });

    // Create test production file
    writeFileSync(
      testProdFile,
      JSON.stringify({
        version: "1.1",
        verbs: {
          gostar: { prepositions: ["de"] },
          assistir: { prepositions: ["a", "—"], note: "a (watch), — (assist)" },
        },
      }),
    );

    // Create test lemma files
    writeFileSync(
      `${testLemmasDir}/gostar.json`,
      JSON.stringify({
        id: "gostar",
        frequencyRank: 50,
        transitivity: "transitive",
      }),
    );

    writeFileSync(
      `${testLemmasDir}/assistir.json`,
      JSON.stringify({
        id: "assistir",
        frequencyRank: 100,
        transitivity: "transitive",
      }),
    );
  });

  afterEach(() => {
    rmSync(testLemmasDir, { recursive: true, force: true });
    rmSync(testProdFile, { force: true });
  });

  test("adds regencia field to lemma file", () => {
    const result = updateLemmaFiles(testProdFile, testLemmasDir);

    const lemmaData = JSON.parse(readFileSync(`${testLemmasDir}/gostar.json`, "utf-8"));

    assert.deepStrictEqual(lemmaData.regencia, ["de"]);
    assert.strictEqual(result.updated, 2);
  });

  test("preserves existing lemma fields", () => {
    updateLemmaFiles(testProdFile, testLemmasDir);

    const lemmaData = JSON.parse(readFileSync(`${testLemmasDir}/gostar.json`, "utf-8"));

    assert.strictEqual(lemmaData.id, "gostar");
    assert.strictEqual(lemmaData.frequencyRank, 50);
    assert.strictEqual(lemmaData.transitivity, "transitive");
  });

  test("reports verbs not found in lemmas directory", () => {
    const testProdWithMissing = "Data/source/regencia-production-missing-test.json";
    writeFileSync(
      testProdWithMissing,
      JSON.stringify({
        version: "1.1",
        verbs: {
          gostar: { prepositions: ["de"] },
          nonexistent: { prepositions: ["a"] },
        },
      }),
    );

    const result = updateLemmaFiles(testProdWithMissing, testLemmasDir);

    assert.strictEqual(result.updated, 1);
    assert.strictEqual(result.notFound, 1);

    rmSync(testProdWithMissing, { force: true });
  });
});
