#!/usr/bin/env node
/**
 * agent-verify.ts - Run tests and output TOON summary
 *
 * Use during Claude session to verify changes without verbose output.
 *
 * Usage:
 *   node agent-verify.ts              # Run iOS tests
 *   node agent-verify.ts --scripts    # Run scripts tests
 *   node agent-verify.ts --build-only # Just build, no tests
 */

import { spawnSync } from "node:child_process";
import { resolve, dirname } from "node:path";
import { fileURLToPath } from "node:url";

const __dirname = dirname(fileURLToPath(import.meta.url));
const ROOT = resolve(__dirname, "..");

const args = process.argv.slice(2);
const scriptsMode = args.includes("--scripts");
const buildOnly = args.includes("--build-only");

interface TestResult {
  passed: boolean;
  testsRun?: number;
  testsPassed?: number;
  testsFailed?: number;
  buildTime?: number;
  errors?: string[];
  warnings?: string[];
}

function runScriptsTests(): TestResult {
  const result = spawnSync("npm", ["test"], {
    cwd: resolve(ROOT, "scripts"),
    encoding: "utf-8",
    timeout: 120000,
  });

  const output = result.stdout + result.stderr;
  const passed = result.status === 0;

  // Parse test output (varies by test runner)
  const testsMatch = output.match(/(\d+)\s+pass/i);
  const failsMatch = output.match(/(\d+)\s+fail/i);

  return {
    passed,
    testsPassed: testsMatch ? parseInt(testsMatch[1]) : undefined,
    testsFailed: failsMatch ? parseInt(failsMatch[1]) : 0,
  };
}

function runIOSTests(): TestResult {
  const action = buildOnly ? "build" : "test";
  const cmd = `xcodebuild ${action} -scheme ViaVeredaApp -destination 'platform=iOS Simulator,name=iPhone 14 Pro' 2>&1 | xcsift -f toon`;

  const result = spawnSync("sh", ["-c", cmd], {
    cwd: ROOT,
    encoding: "utf-8",
    timeout: 300000,
  });

  const output = result.stdout || "";
  const passed = result.status === 0;

  // Parse xcsift toon output
  // The format includes structured test results
  const testsMatch = output.match(/tests?:\s*(\d+)/i);
  const passedMatch = output.match(/passed:\s*(\d+)/i);
  const failedMatch = output.match(/failed:\s*(\d+)/i);
  const timeMatch = output.match(/time:\s*([\d.]+)/i);

  // Extract errors if present
  const errors: string[] = [];
  const errorMatches = output.matchAll(/error:\s*(.+)/gi);
  for (const match of errorMatches) {
    errors.push(match[1].trim());
  }

  const warnings: string[] = [];
  const warningMatches = output.matchAll(/warning:\s*(.+)/gi);
  for (const match of warningMatches) {
    warnings.push(match[1].trim());
  }

  return {
    passed,
    testsRun: testsMatch ? parseInt(testsMatch[1]) : undefined,
    testsPassed: passedMatch ? parseInt(passedMatch[1]) : undefined,
    testsFailed: failedMatch ? parseInt(failedMatch[1]) : 0,
    buildTime: timeMatch ? parseFloat(timeMatch[1]) : undefined,
    errors: errors.length > 0 ? errors.slice(0, 5) : undefined, // Limit to 5
    warnings: warnings.length > 0 ? warnings.slice(0, 3) : undefined, // Limit to 3
  };
}

function toTOON(result: TestResult, mode: string): string {
  const lines: string[] = [];

  lines.push(`=== VERIFY:${mode} ===`);
  lines.push(`RESULT:${result.passed ? "PASS" : "FAIL"}`);

  if (result.testsRun !== undefined) {
    lines.push(`TESTS:${result.testsPassed || 0}/${result.testsRun}`);
  }
  if (result.testsFailed && result.testsFailed > 0) {
    lines.push(`FAILED:${result.testsFailed}`);
  }
  if (result.buildTime !== undefined) {
    lines.push(`TIME:${result.buildTime.toFixed(1)}s`);
  }

  if (result.errors && result.errors.length > 0) {
    lines.push(`ERRORS:`);
    result.errors.forEach((e) => lines.push(`- ${e.substring(0, 100)}`));
  }

  if (result.warnings && result.warnings.length > 0) {
    lines.push(`WARNINGS:${result.warnings.length}`);
  }

  lines.push(`=== END ===`);

  return lines.join("\n");
}

// Main
function main(): void {
  let result: TestResult;
  let mode: string;

  if (scriptsMode) {
    mode = "scripts";
    console.error("Running scripts tests...");
    result = runScriptsTests();
  } else {
    mode = buildOnly ? "build" : "test";
    console.error(`Running iOS ${mode}...`);
    result = runIOSTests();
  }

  console.log("");
  console.log(toTOON(result, mode));

  process.exit(result.passed ? 0 : 1);
}

main();
