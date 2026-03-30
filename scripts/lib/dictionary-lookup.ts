/**
 * dictionary-lookup.ts
 *
 * High-level dictionary lookup with normalization.
 * Combines word normalization with dictionary extraction for maximum coverage.
 */

import { execSync } from "node:child_process";
import * as fs from "node:fs";
import * as path from "node:path";
import { getNormalizedCandidates, normalizeWord } from "./normalize-portuguese.ts";

// =============================================================================
// Types
// =============================================================================

export interface DictionaryMeaning {
  partOfSpeech?: string;
  translations: string[];
  context?: string;
  examples: Array<{
    portuguese: string;
    english?: string;
  }>;
}

export interface DictionaryEntry {
  word: string;
  entryId: string;
  pronunciation?: string;
  meanings: DictionaryMeaning[];
}

export interface LookupResult {
  query: string;
  normalizedForm?: string;
  found: boolean;
  entries: DictionaryEntry[];
  candidatesTried: string[];
}

interface DictionaryIndex {
  entries: Map<string, DictionaryEntry[]>;
  stats: {
    totalEntries: number;
    loadedAt: Date;
  };
}

// =============================================================================
// Module state
// =============================================================================

let dictionaryIndex: DictionaryIndex | null = null;

// =============================================================================
// Dictionary paths
// =============================================================================

const DICT_PATHS = [
  "/System/Library/AssetsV2/com_apple_MobileAsset_DictionaryServices_dictionary3macOS/60ce354f52054974e2e205352779402f1aa296c2.asset/AssetData/Portuguese - English.dictionary",
  "/Library/Dictionaries/Portuguese - English.dictionary",
  `${process.env.HOME}/Library/Dictionaries/Portuguese - English.dictionary`,
];

function findDictionaryPath(): string | null {
  for (const dictPath of DICT_PATHS) {
    const bodyPath = path.join(dictPath, "Contents/Resources/Body.data");
    if (fs.existsSync(bodyPath)) {
      return bodyPath;
    }
  }
  return null;
}

// =============================================================================
// Dictionary loading (lazy, cached)
// =============================================================================

/**
 * Load the dictionary index. Called automatically on first lookup.
 * Can be called explicitly to pre-warm the cache.
 */
export async function loadDictionary(): Promise<boolean> {
  if (dictionaryIndex) {
    return true;
  }

  const bodyPath = findDictionaryPath();
  if (!bodyPath) {
    console.error("Dictionary not found");
    return false;
  }

  console.log("Loading dictionary index...");
  const startTime = Date.now();

  const pythonScript = `
import zlib
import json
import sys

body_path = sys.argv[1]

with open(body_path, 'rb') as f:
    data = f.read()

all_xml = []
offset = 0
block_count = 0
successful_blocks = 0

while offset < len(data):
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
    const tempScript = "/tmp/dict_extract_lib.py";
    fs.writeFileSync(tempScript, pythonScript);

    const result = execSync(`python3 "${tempScript}" "${bodyPath}"`, {
      maxBuffer: 200 * 1024 * 1024,
      encoding: "utf-8",
    });

    const parsed = JSON.parse(result);
    const allXml: string = parsed.xml;

    // Parse entries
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

    dictionaryIndex = {
      entries,
      stats: {
        totalEntries,
        loadedAt: new Date(),
      },
    };

    const elapsed = Date.now() - startTime;
    console.log(`Dictionary loaded: ${totalEntries} entries in ${elapsed}ms`);
    return true;
  } catch (error) {
    console.error("Failed to load dictionary:", error);
    return false;
  }
}

// =============================================================================
// Entry parsing
// =============================================================================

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

  // Parse grammatical blocks
  const grambBlocks = content.match(
    /<span[^>]*class="gramb[^"]*"[^>]*>.*?(?=<span[^>]*class="gramb|<span[^>]*class="idmb|<\/d:entry>)/gs,
  ) || [content];

  for (const grambBlock of grambBlocks) {
    const posMatch = grambBlock.match(/<span[^>]*d:pos="[^"]*"[^>]*class="ps[^"]*"[^>]*>([^<]+)/);
    const partOfSpeech = posMatch ? cleanHtml(posMatch[1]) : undefined;

    const grambRegMatch = grambBlock.match(
      /<span[^>]*class="x_xdh"[^>]*>.*?<span[^>]*class="reg"[^>]*>([^<]+)/s,
    );
    const grambRegion = grambRegMatch ? cleanHtml(grambRegMatch[1]) : undefined;

    const sembBlocks =
      grambBlock.match(
        /<span[^>]*class="semb[^"]*"[^>]*>.*?(?=<span[^>]*class="semb|<span[^>]*class="gramb|<span[^>]*class="idmb|$)/gs,
      ) || [];

    for (const block of sembBlocks) {
      const meaning: DictionaryMeaning = {
        partOfSpeech,
        translations: [],
        examples: [],
      };

      if (grambRegion) {
        meaning.context = grambRegion;
      }

      const fldMatch = block.match(/<span[^>]*class="fld"[^>]*>([^<]+)/);
      if (fldMatch) {
        const fld = cleanHtml(fldMatch[1]);
        meaning.context = meaning.context ? `${meaning.context} - ${fld}` : fld;
      }

      const regMatch = block.match(/<span[^>]*class="reg"[^>]*>([^<]+)/);
      if (regMatch && !grambRegion) {
        const region = cleanHtml(regMatch[1]);
        meaning.context = meaning.context ? `${region} - ${meaning.context}` : region;
      }

      const indMatch = block.match(/<span[^>]*class="ind"[^>]*>.*?\(([^)]+)\)/s);
      if (indMatch) {
        const indication = cleanHtml(indMatch[1]);
        meaning.context = meaning.context
          ? `${meaning.context} (${indication})`
          : `(${indication})`;
      }

      const transMatches = block.matchAll(
        /<span[^>]*d:def="[^"]*"[^>]*class="trans"[^>]*>(.*?)<d:def><\/d:def><\/span>/gs,
      );
      for (const m of transMatches) {
        const translation = cleanHtml(m[1]);
        if (translation && !meaning.translations.includes(translation)) {
          meaning.translations.push(translation);
        }
      }

      const exgPattern =
        /<span[^>]*class="exg[^"]*"[^>]*>.*?(?=<span[^>]*class="(?:semb|exg)|<\/span><\/span><\/d:entry>|$)/gs;
      let exgMatch;
      while ((exgMatch = exgPattern.exec(block)) !== null) {
        const exgContent = exgMatch[0];
        const ptMatch = exgContent.match(/<span[^>]*class="ex"[^>]*>(.*?)<\/span>\s*<\/span>/s);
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

  // Fallback parsing if no semb blocks
  if (entry.meanings.length === 0) {
    const posMatch = content.match(/<span[^>]*d:pos="[^"]*"[^>]*class="ps[^"]*"[^>]*>([^<]+)/);
    const partOfSpeech = posMatch ? cleanHtml(posMatch[1]) : undefined;

    const meaning: DictionaryMeaning = {
      partOfSpeech,
      translations: [],
      examples: [],
    };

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
// Lookup functions
// =============================================================================

/**
 * Look up a word in the dictionary with automatic normalization.
 * Tries the original form first, then normalized variants.
 */
export async function lookup(word: string): Promise<LookupResult> {
  // Ensure dictionary is loaded
  if (!dictionaryIndex) {
    const loaded = await loadDictionary();
    if (!loaded) {
      return {
        query: word,
        found: false,
        entries: [],
        candidatesTried: [],
      };
    }
  }

  const candidates = getNormalizedCandidates(word);
  const candidatesTried: string[] = [];

  for (const candidate of candidates) {
    candidatesTried.push(candidate);
    const entries = dictionaryIndex!.entries.get(candidate);

    if (entries && entries.length > 0) {
      return {
        query: word,
        normalizedForm: candidate !== word.toLowerCase() ? candidate : undefined,
        found: true,
        entries,
        candidatesTried,
      };
    }
  }

  return {
    query: word,
    found: false,
    entries: [],
    candidatesTried,
  };
}

/**
 * Look up multiple words, returning results for each
 */
export async function lookupMany(words: string[]): Promise<Map<string, LookupResult>> {
  // Ensure dictionary is loaded once
  if (!dictionaryIndex) {
    await loadDictionary();
  }

  const results = new Map<string, LookupResult>();
  for (const word of words) {
    results.set(word, await lookup(word));
  }
  return results;
}

/**
 * Check if a word exists in the dictionary (with normalization)
 */
export async function exists(word: string): Promise<boolean> {
  const result = await lookup(word);
  return result.found;
}

/**
 * Get dictionary stats
 */
export function getStats(): { totalEntries: number; loadedAt: Date } | null {
  return dictionaryIndex?.stats || null;
}

/**
 * Clear the dictionary cache (for testing or memory management)
 */
export function clearCache(): void {
  dictionaryIndex = null;
}
