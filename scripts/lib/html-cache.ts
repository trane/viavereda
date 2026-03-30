import fs from 'node:fs';
import path from 'node:path';
import { ensureDir } from './file-utils.ts';

export const CACHE_DIR = path.resolve(process.cwd(), '../data/cache');

/**
 * Get cached HTML for a verb, or fetch from website if not cached
 * @param verb - Verb infinitive (e.g., "ser", "estar")
 * @param forceRefresh - If true, fetch fresh even if cached
 * @returns HTML content as string
 */
export async function getCachedHTML(verb: string, forceRefresh: boolean): Promise<string> {
  ensureDir(CACHE_DIR);

  const cachePath = path.join(CACHE_DIR, `verbo-${verb}.html`);

  // Check cache first
  if (!forceRefresh && fs.existsSync(cachePath)) {
    console.log(`  📦 Using cached HTML (use --force-refresh to update)`);
    return fs.readFileSync(cachePath, 'utf-8');
  }

  // Fetch from website
  const reason = forceRefresh ? 'forced refresh' : 'cache miss';
  console.log(`  🌐 Fetching from conjugacao.com.br (${reason})...`);

  const url = `https://www.conjugacao.com.br/verbo-${verb}/`;
  const html = await fetchWithRetry(url);

  // Save to cache
  fs.writeFileSync(cachePath, html, 'utf-8');
  console.log(`  💾 Cached HTML saved`);

  return html;
}

/**
 * Fetch regência verbal pages if not already cached
 * These are reference pages, fetched once and reused
 */
export async function fetchRegenciaPages(): Promise<void> {
  ensureDir(CACHE_DIR);

  const pages = [
    {
      name: 'regencia-verbal-e-nominal.html',
      url: 'https://www.conjugacao.com.br/regencia-verbal-e-nominal/',
    },
    {
      name: 'regencia-verbal.html',
      url: 'https://www.conjugacao.com.br/regencia-verbal/',
    },
  ];

  console.log('Fetching regência verbal pages...');

  let allCached = true;
  for (const page of pages) {
    const cachePath = path.join(CACHE_DIR, page.name);

    if (fs.existsSync(cachePath)) {
      console.log(`  📦 ${page.name} (cached)`);
    } else {
      allCached = false;
      break;
    }
  }

  if (allCached) {
    console.log('  ✓ Regência pages ready\n');
    return;
  }

  // Fetch missing pages
  for (const page of pages) {
    const cachePath = path.join(CACHE_DIR, page.name);

    if (!fs.existsSync(cachePath)) {
      console.log(`  🌐 Fetching ${page.name}...`);
      const html = await fetchWithRetry(page.url);
      fs.writeFileSync(cachePath, html, 'utf-8');
      console.log(`  💾 Saved to cache`);

      // Delay between requests
      await new Promise(resolve => setTimeout(resolve, 1000));
    }
  }

  console.log('  ✓ Regência pages ready\n');
}

/**
 * Fetch URL with exponential backoff retry (3 attempts)
 */
async function fetchWithRetry(url: string, maxRetries: number = 3): Promise<string> {
  for (let attempt = 0; attempt <= maxRetries; attempt++) {
    try {
      const response = await fetch(url);

      if (!response.ok) {
        throw new Error(`HTTP ${response.status}: ${response.statusText}`);
      }

      return await response.text();
    } catch (error) {
      if (attempt === maxRetries) {
        const message = error instanceof Error ? error.message : String(error);
        throw new Error(`Failed after ${maxRetries} retries: ${message}`);
      }

      const delay = Math.pow(2, attempt) * 1000; // 1s, 2s, 4s
      const errorMsg = error instanceof Error ? error.message : String(error);
      console.log(`  ⚠️  Retry ${attempt + 1}/${maxRetries} after ${delay}ms (${errorMsg})`);
      await new Promise(resolve => setTimeout(resolve, delay));
    }
  }

  throw new Error('Unreachable');
}
