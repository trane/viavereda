#!/usr/bin/env node
/**
 * dictionary-extract-spike.ts
 *
 * Spike to extract structured data from macOS Portuguese-English dictionary bundles.
 *
 * Usage: node dictionary-extract-spike.ts [word1] [word2] ...
 *        node dictionary-extract-spike.ts              # Uses default test words
 *
 * This script parses the .dictionary bundle files directly to extract:
 * - Word headings
 * - Multiple meanings with context labels
 * - Example sentences
 * - Parts of speech
 * - Pronunciation (where available)
 */

import { execSync } from "node:child_process";
import * as fs from "node:fs";
import * as path from "node:path";

// =============================================================================
// Types
// =============================================================================

interface Meaning {
  partOfSpeech?: string;
  translations: string[];
  context?: string;
  examples: Array<{
    portuguese: string;
    english?: string;
  }>;
}

interface DictionaryEntry {
  word: string;
  entryId: string;
  pronunciation?: string;
  meanings: Meaning[];
  rawXml?: string;
}

interface ExtractionResult {
  success: boolean;
  entries: Map<string, DictionaryEntry[]>;
  stats: {
    totalEntries: number;
    totalBlocks: number;
    successfulBlocks: number;
    xmlSize: number;
  };
}

// =============================================================================
// Constants
// =============================================================================

// Path to Portuguese-English dictionary (macOS system location)
const DICT_PATHS = [
  "/System/Library/AssetsV2/com_apple_MobileAsset_DictionaryServices_dictionary3macOS/60ce354f52054974e2e205352779402f1aa296c2.asset/AssetData/Portuguese - English.dictionary",
  "/Library/Dictionaries/Portuguese - English.dictionary",
  `${process.env.HOME}/Library/Dictionaries/Portuguese - English.dictionary`,
];

const DEFAULT_TEST_WORDS = ["quadra", "capital", "banco", "grama", "fazer", "casa", "prato"];

// =============================================================================
// Dictionary Parser (uses Python for zlib decompression)
// =============================================================================

function findDictionaryPath(): string | null {
  for (const dictPath of DICT_PATHS) {
    const bodyPath = path.join(dictPath, "Contents/Resources/Body.data");
    if (fs.existsSync(bodyPath)) {
      return bodyPath;
    }
  }
  return null;
}

function extractAllEntries(bodyDataPath: string): ExtractionResult {
  // Use Python for zlib decompression (more reliable than Node's zlib for this format)
  const pythonScript = `
import zlib
import json
import sys

body_path = sys.argv[1]

with open(body_path, 'rb') as f:
    data = f.read()

# Extract all valid zlib blocks
all_xml = []
offset = 0
block_count = 0
successful_blocks = 0

while offset < len(data):
    # Find next zlib header
    zlib_start = -1
    for i in range(offset, min(offset + 100000, len(data) - 2)):
        if data[i:i+2] in [b'\\x78\\xda', b'\\x78\\x9c']:
            zlib_start = i
            break

    if zlib_start == -1:
        break

    try:
        decompressor = zlib.decompressobj()
        decompressed = decompressor.decompress(data[zlib_start:zlib_start + 500000])
        successful_blocks += 1

        # Skip 2-byte length prefix
        if len(decompressed) > 2:
            xml_content = decompressed[2:].decode('utf-8', errors='replace')
            all_xml.append(xml_content)
    except:
        pass

    offset = zlib_start + 1
    block_count += 1

    if block_count > 900:
        break

result = {
    'xml': ''.join(all_xml),
    'stats': {
        'totalBlocks': block_count,
        'successfulBlocks': successful_blocks
    }
}

print(json.dumps(result))
`;

  try {
    const tempScript = "/tmp/dict_extract.py";
    fs.writeFileSync(tempScript, pythonScript);

    const result = execSync(`python3 "${tempScript}" "${bodyDataPath}"`, {
      maxBuffer: 200 * 1024 * 1024, // 200MB buffer
      encoding: "utf-8",
    });

    const parsed = JSON.parse(result);
    const allXml: string = parsed.xml;

    // Parse entries from XML
    const entries = new Map<string, DictionaryEntry[]>();
    const entryRegex =
      /<d:entry[^>]*id="([^"]*)"[^>]*d:title="([^"]*)"[^>]*class="entry"[^>]*>(.*?)<\/d:entry>/gs;

    let match;
    let totalEntries = 0;

    while ((match = entryRegex.exec(allXml)) !== null) {
      const [, entryId, title, content] = match;
      const wordKey = title.toLowerCase().trim();

      const entry = parseEntry(entryId, title, content);

      if (!entries.has(wordKey)) {
        entries.set(wordKey, []);
      }
      entries.get(wordKey)!.push(entry);
      totalEntries++;
    }

    return {
      success: true,
      entries,
      stats: {
        totalEntries,
        totalBlocks: parsed.stats.totalBlocks,
        successfulBlocks: parsed.stats.successfulBlocks,
        xmlSize: allXml.length,
      },
    };
  } catch (error) {
    console.error("Error extracting dictionary:", error);
    return {
      success: false,
      entries: new Map(),
      stats: { totalEntries: 0, totalBlocks: 0, successfulBlocks: 0, xmlSize: 0 },
    };
  }
}

function parseEntry(entryId: string, title: string, content: string): DictionaryEntry {
  const entry: DictionaryEntry = {
    word: title,
    entryId,
    meanings: [],
  };

  // Extract pronunciation
  const pronMatch = content.match(/<span[^>]*class="ph"[^>]*>([^<]+)/);
  if (pronMatch) {
    entry.pronunciation = cleanHtml(pronMatch[1]);
  }

  // Parse grammatical blocks (gramb = grammatical block, each has a part of speech)
  // Some entries have multiple gramb blocks (e.g., grama: masculine noun + feminine noun)
  const grambBlocks = content.match(
    /<span[^>]*class="gramb[^"]*"[^>]*>.*?(?=<span[^>]*class="gramb|<span[^>]*class="idmb|<\/d:entry>)/gs,
  ) || [content];

  for (const grambBlock of grambBlocks) {
    // Get part of speech for this gramb block
    const posMatch = grambBlock.match(/<span[^>]*d:pos="[^"]*"[^>]*class="ps[^"]*"[^>]*>([^<]+)/);
    const partOfSpeech = posMatch ? cleanHtml(posMatch[1]) : undefined;

    // Check for region label at gramb level (like "Brazil" for grama feminine)
    const grambRegMatch = grambBlock.match(
      /<span[^>]*class="x_xdh"[^>]*>.*?<span[^>]*class="reg"[^>]*>([^<]+)/s,
    );
    const grambRegion = grambRegMatch ? cleanHtml(grambRegMatch[1]) : undefined;

    // Parse semantic blocks (semb) within this gramb
    const sembBlocks =
      grambBlock.match(
        /<span[^>]*class="semb[^"]*"[^>]*>.*?(?=<span[^>]*class="semb|<span[^>]*class="gramb|<span[^>]*class="idmb|$)/gs,
      ) || [];

    for (const block of sembBlocks) {
      const meaning: Meaning = {
        partOfSpeech,
        translations: [],
        examples: [],
      };

      // Start with gramb-level region if present (like "Brazil" for grama feminine)
      if (grambRegion) {
        meaning.context = grambRegion;
      }

      // Extract field/domain labels (like "Sport", "Literature")
      const fldMatch = block.match(/<span[^>]*class="fld"[^>]*>([^<]+)/);
      if (fldMatch) {
        const fld = cleanHtml(fldMatch[1]);
        meaning.context = meaning.context ? `${meaning.context} - ${fld}` : fld;
      }

      // Extract region label within semb (like "Brazil")
      const regMatch = block.match(/<span[^>]*class="reg"[^>]*>([^<]+)/);
      if (regMatch && !grambRegion) {
        const region = cleanHtml(regMatch[1]);
        meaning.context = meaning.context ? `${region} - ${meaning.context}` : region;
      }

      // Extract indication/gloss (like "área", "época" - clarifies meaning)
      const indMatch = block.match(/<span[^>]*class="ind"[^>]*>.*?\(([^)]+)\)/s);
      if (indMatch) {
        const indication = cleanHtml(indMatch[1]);
        meaning.context = meaning.context
          ? `${meaning.context} (${indication})`
          : `(${indication})`;
      }

      // Extract translations - look for d:def trans elements (d:def="1" or d:def="2" etc)
      const transMatches = block.matchAll(
        /<span[^>]*d:def="[^"]*"[^>]*class="trans"[^>]*>(.*?)<d:def><\/d:def><\/span>/gs,
      );
      for (const m of transMatches) {
        const translation = cleanHtml(m[1]);
        if (translation && !meaning.translations.includes(translation)) {
          meaning.translations.push(translation);
        }
      }

      // Extract examples - look for exg blocks which contain ex (Portuguese) and trg/trans (English)
      const exgPattern =
        /<span[^>]*class="exg[^"]*"[^>]*>.*?(?=<span[^>]*class="(?:semb|exg)|<\/span><\/span><\/d:entry>|$)/gs;
      let exgMatch;
      while ((exgMatch = exgPattern.exec(block)) !== null) {
        const exgContent = exgMatch[0];

        // Portuguese example - content inside <span class="ex">
        const ptMatch = exgContent.match(/<span[^>]*class="ex"[^>]*>(.*?)<\/span>\s*<\/span>/s);

        // English translation - inside <span class="trg x_xd3"><span class="trans">...</span></span>
        const enMatch = exgContent.match(
          /<span[^>]*class="trg x_xd3"[^>]*>.*?<span[^>]*class="trans"[^>]*>(.*?)<\/span>/s,
        );

        if (ptMatch) {
          const portuguese = cleanHtml(ptMatch[1]);
          const english = enMatch ? cleanHtml(enMatch[1]) : undefined;

          if (portuguese) {
            meaning.examples.push({ portuguese, english });
          }
        }
      }

      if (meaning.translations.length > 0) {
        entry.meanings.push(meaning);
      }
    }
  }

  // If no semb blocks found, try to extract from the whole content
  if (entry.meanings.length === 0) {
    const posMatch = content.match(/<span[^>]*d:pos="[^"]*"[^>]*class="ps[^"]*"[^>]*>([^<]+)/);
    const partOfSpeech = posMatch ? cleanHtml(posMatch[1]) : undefined;

    const meaning: Meaning = {
      partOfSpeech,
      translations: [],
      examples: [],
    };

    // Extract any translations
    const transMatches = content.matchAll(/<span[^>]*class="trans"[^>]*>([^<]+)/g);
    for (const m of transMatches) {
      const translation = cleanHtml(m[1]);
      if (translation && !meaning.translations.includes(translation)) {
        meaning.translations.push(translation);
      }
    }

    if (meaning.translations.length > 0) {
      entry.meanings.push(meaning);
    }
  }

  return entry;
}

function cleanHtml(html: string): string {
  return html
    .replace(/<[^>]+>/g, " ")
    .replace(/\s+/g, " ")
    .trim();
}

// =============================================================================
// Output Formatting
// =============================================================================

function formatEntry(entry: DictionaryEntry): string {
  const lines: string[] = [];

  lines.push(`  Entry ID: ${entry.entryId}`);

  if (entry.pronunciation) {
    lines.push(`  Pronunciation: /${entry.pronunciation}/`);
  }

  for (let i = 0; i < entry.meanings.length; i++) {
    const m = entry.meanings[i];
    lines.push("");

    const posStr = m.partOfSpeech ? ` (${m.partOfSpeech})` : "";
    const ctxStr = m.context ? ` [${m.context}]` : "";
    lines.push(`  Meaning ${i + 1}${posStr}${ctxStr}:`);

    for (const t of m.translations) {
      lines.push(`    - ${t}`);
    }

    if (m.examples.length > 0) {
      lines.push("    Examples:");
      for (const ex of m.examples.slice(0, 3)) {
        const enPart = ex.english ? ` -> ${ex.english}` : "";
        lines.push(`      * ${ex.portuguese}${enPart}`);
      }
    }
  }

  return lines.join("\n");
}

function formatJson(entries: DictionaryEntry[]): object[] {
  return entries.map((e) => ({
    word: e.word,
    entryId: e.entryId,
    pronunciation: e.pronunciation,
    meanings: e.meanings.map((m) => ({
      partOfSpeech: m.partOfSpeech,
      context: m.context,
      translations: m.translations,
      examples: m.examples,
    })),
  }));
}

// =============================================================================
// Main
// =============================================================================

async function main() {
  const args = process.argv.slice(2);
  const jsonOutput = args.includes("--json");
  const words = args.filter((a) => !a.startsWith("--"));
  const testWords = words.length > 0 ? words : DEFAULT_TEST_WORDS;

  console.log("=".repeat(70));
  console.log("macOS Portuguese-English Dictionary Extraction Spike");
  console.log("=".repeat(70));
  console.log();

  // Find dictionary
  const dictPath = findDictionaryPath();
  if (!dictPath) {
    console.error("ERROR: Could not find Portuguese-English dictionary.");
    console.error("");
    console.error("Make sure the dictionary is installed:");
    console.error("  System Settings > General > Dictionary > Portuguese-English");
    console.error("");
    console.error("Searched locations:");
    for (const p of DICT_PATHS) {
      console.error(`  - ${p}`);
    }
    process.exit(1);
  }

  console.log(`Dictionary found: ${path.dirname(path.dirname(dictPath))}`);
  console.log("Extracting entries (this may take a moment)...");
  console.log();

  // Extract all entries
  const result = extractAllEntries(dictPath);

  if (!result.success) {
    console.error("ERROR: Failed to extract dictionary entries.");
    process.exit(1);
  }

  console.log("Extraction Statistics:");
  console.log(`  - Total blocks processed: ${result.stats.totalBlocks}`);
  console.log(`  - Successful decompressions: ${result.stats.successfulBlocks}`);
  console.log(`  - Total XML size: ${(result.stats.xmlSize / 1024 / 1024).toFixed(1)} MB`);
  console.log(`  - Total dictionary entries: ${result.stats.totalEntries}`);
  console.log();

  // Look up test words
  const results: Record<string, object[]> = {};

  for (const word of testWords) {
    const wordLower = word.toLowerCase();
    const entries = result.entries.get(wordLower);

    console.log("=".repeat(70));
    console.log(`WORD: ${word}`);
    console.log("=".repeat(70));

    if (entries && entries.length > 0) {
      console.log(`Found ${entries.length} entry/entries:`);
      console.log();

      for (let i = 0; i < entries.length; i++) {
        if (i > 0) console.log("\n" + "-".repeat(40) + "\n");
        console.log(formatEntry(entries[i]));
      }

      if (jsonOutput) {
        results[word] = formatJson(entries);
      }
    } else {
      console.log("  NOT FOUND");

      // Try partial matches
      const partialMatches = Array.from(result.entries.keys())
        .filter((k) => k.includes(wordLower) || wordLower.includes(k))
        .slice(0, 5);

      if (partialMatches.length > 0) {
        console.log(`  Partial matches: ${partialMatches.join(", ")}`);
      }
    }

    console.log();
  }

  // JSON output
  if (jsonOutput) {
    console.log("=".repeat(70));
    console.log("JSON OUTPUT");
    console.log("=".repeat(70));
    console.log(JSON.stringify(results, null, 2));
  }

  // Summary
  console.log("=".repeat(70));
  console.log("SUMMARY");
  console.log("=".repeat(70));
  console.log(`
This spike demonstrates direct parsing of macOS dictionary bundles.

Capabilities:
  - Extracts all ${result.stats.totalEntries} dictionary entries
  - Parses multiple meanings per word
  - Extracts parts of speech (noun, verb, etc.)
  - Extracts context labels (basketball, geography, etc.)
  - Extracts example sentences with translations
  - Extracts pronunciation (IPA)

Limitations:
  - Dictionary path may vary by macOS version
  - Requires Python for zlib decompression (Node's zlib struggles with this format)
  - HTML parsing is regex-based (could miss edge cases)
  - No access to audio files for pronunciation

Data Quality:
  - Oxford Portuguese Dictionary (licensed content)
  - Rich structured data with examples
  - Good coverage of common words

Next Steps:
  - Build a proper index for fast lookups
  - Export to JSON format for app consumption
  - Add audio pronunciation lookup
  - Handle edge cases in HTML parsing
`);
}

main().catch(console.error);
