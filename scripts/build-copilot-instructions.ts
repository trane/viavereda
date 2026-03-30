import { readdir, readFile, writeFile, mkdir } from 'node:fs/promises';
import { join, relative, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = dirname(fileURLToPath(import.meta.url));
const ROOT_DIR = join(__dirname, '..');

interface ClaudeFile {
  path: string;
  relPath: string;
  content: string;
  sectionName: string;
}

/**
 * Recursively find all CLAUDE.md files
 */
async function findClaudeFiles(dir: string, files: string[] = []): Promise<string[]> {
  const entries = await readdir(dir, { withFileTypes: true });
  
  for (const entry of entries) {
    const fullPath = join(dir, entry.name);
    
    // Skip common ignore patterns
    if (entry.name === 'node_modules' || 
        entry.name === '.git' || 
        entry.name === 'build' ||
        entry.name === 'dist') {
      continue;
    }
    
    if (entry.isDirectory()) {
      await findClaudeFiles(fullPath, files);
    } else if (entry.name === 'CLAUDE.md') {
      files.push(fullPath);
    }
  }
  
  return files;
}

/**
 * Generate section name from file path
 */
function getSectionName(relPath: string): string {
  if (relPath === 'CLAUDE.md') {
    return 'Root Project Guidelines';
  }
  
  const dirName = dirname(relPath);
  
  if (dirName === 'scripts') {
    return 'Scripts Directory Guidelines';
  }
  
  // Capitalize and format directory name
  return dirName
    .split('/')
    .map(part => part.charAt(0).toUpperCase() + part.slice(1))
    .join(' ') + ' Guidelines';
}

/**
 * Build context trigger based on path
 */
function getContextTrigger(relPath: string): string | null {
  if (relPath === 'CLAUDE.md') {
    return 'For general project structure → See "Root Project Guidelines"';
  }
  
  const dirName = dirname(relPath);
  const sectionName = getSectionName(relPath);
  
  if (dirName === 'scripts') {
    return 'When working with **scripts/** directory → See "Scripts Directory Guidelines"';
  }
  
  if (dirName.includes('ios') || dirName.includes('swift')) {
    return 'When working with **iOS/Swift** code → See "iOS Development Configuration"';
  }
  
  return `When working with **${dirName}/** → See "${sectionName}"`;
}

/**
 * Assemble the copilot instructions file
 */
async function buildCopilotInstructions(): Promise<void> {
  console.log('🔍 Finding CLAUDE.md files...');
  
  const claudeFilePaths = await findClaudeFiles(ROOT_DIR);
  claudeFilePaths.sort(); // Deterministic order
  
  console.log(`📁 Found ${claudeFilePaths.length} CLAUDE.md file(s)`);
  
  // Read all files
  const claudeFiles: ClaudeFile[] = await Promise.all(
    claudeFilePaths.map(async (path) => {
      const relPath = relative(ROOT_DIR, path);
      const content = await readFile(path, 'utf-8');
      const sectionName = getSectionName(relPath);
      
      return { path, relPath, content, sectionName };
    })
  );
  
  // Build context triggers
  const triggers = claudeFiles
    .map(f => getContextTrigger(f.relPath))
    .filter((t): t is string => t !== null);
  
  // Assemble document
  const sections = claudeFiles.map(f => 
    `## ${f.sectionName}\n\n${f.content.trim()}`
  );
  
  const output = `# Via Vereda - GitHub Copilot Instructions

> **Context Triggers:**
${triggers.map(t => `> - ${t}`).join('\n')}

---

${sections.join('\n\n---\n\n')}

---

*🤖 This file is auto-generated from CLAUDE.md files. Do not edit directly.*
*To update: modify CLAUDE.md files and commit them. The pre-commit hook will regenerate this file.*
`;

  // Ensure .github directory exists
  const githubDir = join(ROOT_DIR, '.github');
  await mkdir(githubDir, { recursive: true });
  
  // Write output
  const outputPath = join(githubDir, 'copilot-instructions.md');
  await writeFile(outputPath, output, 'utf-8');
  
  console.log(`✅ Generated: ${relative(ROOT_DIR, outputPath)}`);
  console.log(`📝 Assembled ${claudeFiles.length} section(s)`);
}

// Run if executed directly
if (import.meta.url === `file://${process.argv[1]}`) {
  buildCopilotInstructions().catch((error) => {
    console.error('❌ Build failed:', error);
    process.exit(1);
  });
}

export { buildCopilotInstructions };
