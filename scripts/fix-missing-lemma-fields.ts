import { readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";

const fixes = {
  agradar: { frequencyRank: 593, transitivity: "transitive" },
  apaixonar: { frequencyRank: 966, transitivity: "transitive" },
  aspirar: { frequencyRank: 800, transitivity: "transitive" },
  assistir: { frequencyRank: 239, transitivity: "transitive" },
  casar: { frequencyRank: 180, transitivity: "transitive" },
  concordar: { frequencyRank: 327, transitivity: "transitive" },
  confiar: { frequencyRank: 525, transitivity: "transitive" },
  consistir: { frequencyRank: 243, transitivity: "transitive" },
  depender: { frequencyRank: 188, transitivity: "transitive" },
  desistir: { frequencyRank: 522, transitivity: "transitive" },
  divorciar: { frequencyRank: 900, transitivity: "transitive" },
  esquecer: { frequencyRank: 155, transitivity: "transitive" },
  importar: { frequencyRank: 258, transitivity: "transitive" },
  insistir: { frequencyRank: 325, transitivity: "transitive" },
  namorar: { frequencyRank: 897, transitivity: "transitive" },
  obedecer: { frequencyRank: 544, transitivity: "transitive" },
  perdoar: { frequencyRank: 605, transitivity: "transitive" },
  pertencer: { frequencyRank: 195, transitivity: "transitive" },
  preferir: { frequencyRank: 218, transitivity: "transitive" },
  sonhar: { frequencyRank: 433, transitivity: "transitive" },
  torcer: { frequencyRank: 681, transitivity: "transitive" },
  visar: { frequencyRank: 350, transitivity: "transitive" },
  votar: { frequencyRank: 310, transitivity: "transitive" },
};

const lemmasDir = "../Data/source/lemmas";

console.log("Fixing 23 lemma files with missing fields...\n");

for (const [lemma, fields] of Object.entries(fixes)) {
  const filePath = join(lemmasDir, `${lemma}.json`);
  const content = JSON.parse(readFileSync(filePath, "utf-8"));

  // Build updated lemma with fields in correct order
  const updated = {
    id: content.id,
    frequencyRank: fields.frequencyRank,
    transitivity: fields.transitivity,
    regencia: content.regencia,
  };

  writeFileSync(filePath, JSON.stringify(updated, null, 2) + "\n");
  console.log(
    `✓ Fixed ${lemma}: rank=${fields.frequencyRank}, transitivity=${fields.transitivity}`,
  );
}

console.log("\n✓ All 23 lemma files updated successfully");
console.log('\nNext: Run "node assemble-app-data.ts" to regenerate app-data.json');
