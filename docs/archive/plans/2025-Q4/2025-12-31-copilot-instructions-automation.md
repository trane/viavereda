# Copilot Instructions Automation Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Automatically generate `.github/copilot-instructions.md` from CLAUDE.md files on commit

**Architecture:** Build script discovers and assembles all CLAUDE.md files into a single copilot-instructions.md. Git hook (via existing lint-staged) triggers rebuild when CLAUDE.md files are committed, auto-staging the result.

**Tech Stack:** Node.js v24 (native TypeScript), simple-git-hooks, lint-staged, fs/promises

---

## Task 1: Create Build Script

**Files:**
- Create: `scripts/build-copilot-instructions.ts`

**Step 1: Write the build script**

Create `scripts/build-copilot-instructions.ts`:

```typescript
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
```

**Step 2: Test the script manually**

Run from scripts directory:

```bash
cd scripts && node build-copilot-instructions.ts
```

Expected output:
```
🔍 Finding CLAUDE.md files...
📁 Found 2 CLAUDE.md file(s)
✅ Generated: .github/copilot-instructions.md
📝 Assembled 2 section(s)
```

**Step 3: Verify generated file exists**

Check the generated file:

```bash
cat ../.github/copilot-instructions.md
```

Expected: File exists with proper header, context triggers, and both CLAUDE.md sections

**Step 4: Commit**

```bash
git add build-copilot-instructions.ts
git commit -m "feat: add copilot instructions build script"
```

---

## Task 2: Configure Git Hook Integration

**Files:**
- Modify: `scripts/package.json` (lines 14-17)

**Step 1: Update lint-staged configuration**

Modify the `lint-staged` section in `scripts/package.json`:

```json
  "lint-staged": {
    "*": "oxfmt --no-error-on-unmatched-pattern",
    "**/CLAUDE.md": "cd scripts && node build-copilot-instructions.ts && git add ../.github/copilot-instructions.md"
  },
```

**Step 2: Verify configuration syntax**

Check JSON is valid:

```bash
cd scripts && node -e "console.log(JSON.parse(require('fs').readFileSync('package.json', 'utf-8')).['lint-staged'])"
```

Expected: Object with two keys printed

**Step 3: Commit configuration**

```bash
git add package.json
git commit -m "feat: add git hook for copilot instructions"
```

---

## Task 3: Initialize Git Hooks

**Step 1: Ensure simple-git-hooks is installed**

```bash
cd scripts && npm install
```

Expected: Dependencies installed

**Step 2: Run prepare script to install hooks**

```bash
cd scripts && npm run prepare
```

Expected output:
```
> simple-git-hooks
✔ Successfully set pre-commit hook
```

**Step 3: Verify hook file exists**

```bash
cat ../.git/hooks/pre-commit
```

Expected: File exists and contains `lint-staged` command

**Step 4: Commit (if any changes)**

```bash
# Only if package-lock.json changed
git add package-lock.json
git commit -m "chore: install git hooks"
```

---

## Task 4: Test End-to-End Hook

**Step 1: Make test change to CLAUDE.md**

Add a test comment to root CLAUDE.md:

```bash
echo "\n<!-- Test change -->" >> ../CLAUDE.md
```

**Step 2: Stage and commit the change**

```bash
git add ../CLAUDE.md
git commit -m "test: verify copilot instructions hook"
```

Expected output should include:
```
📝 CLAUDE.md detected - regenerating copilot instructions...
✅ Generated: .github/copilot-instructions.md
```

**Step 3: Verify copilot-instructions.md was auto-staged**

```bash
git show HEAD:.github/copilot-instructions.md | tail -5
```

Expected: File includes the test comment content

**Step 4: Remove test comment**

```bash
# Edit ../CLAUDE.md to remove "<!-- Test change -->"
git add ../CLAUDE.md
git commit -m "test: clean up test change"
```

Expected: Hook runs again, regenerates without test comment

---

## Task 5: Generate Initial Copilot Instructions

**Step 1: Run build script to create initial file**

```bash
cd scripts && node build-copilot-instructions.ts
```

Expected: Generates `.github/copilot-instructions.md`

**Step 2: Review generated content**

```bash
head -30 ../.github/copilot-instructions.md
```

Verify:
- Header with "Via Vereda - GitHub Copilot Instructions"
- Context triggers section with proper formatting
- Content from root CLAUDE.md
- Content from scripts/CLAUDE.md

**Step 3: Commit the generated file**

```bash
git add ../.github/copilot-instructions.md
git commit -m "feat: add initial copilot instructions"
```

---

## Task 6: Documentation

**Step 1: Add usage notes to root CLAUDE.md**

Add section before the iOS section:

```markdown
## GitHub Copilot Integration

**For Copilot users:** This project includes a `.github/copilot-instructions.md` file that's automatically generated from all CLAUDE.md files in the repository.

- **When updating guidelines:** Edit the relevant CLAUDE.md file(s)
- **Automatic sync:** The pre-commit hook regenerates copilot-instructions.md
- **Manual regeneration:** Run `cd scripts && node build-copilot-instructions.ts`

---
```

**Step 2: Test regeneration**

```bash
git add ../CLAUDE.md
git commit -m "docs: add copilot integration notes"
```

Expected: Hook automatically updates copilot-instructions.md

**Step 3: Verify both files were committed**

```bash
git show HEAD --name-only
```

Expected: Shows both CLAUDE.md and .github/copilot-instructions.md

---

## Verification Checklist

After completing all tasks, verify:

- [ ] Build script runs successfully: `cd scripts && node build-copilot-instructions.ts`
- [ ] Generated file exists: `.github/copilot-instructions.md`
- [ ] File contains context triggers at the top
- [ ] File includes all CLAUDE.md sections
- [ ] Git hook triggers on CLAUDE.md commit
- [ ] Generated file is auto-staged with commit
- [ ] Manual changes to CLAUDE.md regenerate copilot-instructions.md
- [ ] All changes are committed

## Testing Commands

```bash
# Test build script
cd scripts && node build-copilot-instructions.ts

# Test type checking
cd scripts && npm run typecheck

# Test hook (make small change to CLAUDE.md and commit)
echo "\n<!-- test -->" >> CLAUDE.md
git add CLAUDE.md
git commit -m "test: hook"
git reset HEAD~1  # Undo test commit
git checkout CLAUDE.md  # Restore file
```
