/* eslint-disable no-process-exit */
/* eslint-disable no-console */

/**
 * Pre-commit check: fail if any staged frontend test file contains a [runme] tag.
 * Run from repo root (e.g. node frontend/scripts/check-runme-tags.js).
 */

const { execSync, execFileSync } = require('child_process');

const FRONTEND_TEST_RE = /^frontend\/tests\/.*\.js$/;

function getStagedTestFiles() {
  const out = execSync('git diff --cached --name-only --diff-filter=ACM', {
    encoding: 'utf8',
  });
  return out
    .trim()
    .split(/\n/)
    .filter((path) => path && FRONTEND_TEST_RE.test(path));
}

function getStagedContent(file) {
  return execFileSync('git', ['show', `:${file}`], {
    encoding: 'utf8',
    stdio: ['pipe', 'pipe', 'pipe'],
  });
}

function main() {
  const stagedTestFiles = getStagedTestFiles();
  if (stagedTestFiles.length === 0) {
    process.exit(0);
  }

  const filesWithRunme = [];
  for (const file of stagedTestFiles) {
    try {
      const content = getStagedContent(file);
      if (content.includes('[runme]')) {
        filesWithRunme.push(file);
      }
    } catch (_) {
      // File might have been deleted; skip
    }
  }

  if (filesWithRunme.length > 0) {
    console.error('❌ Error: Found [runme] tags in staged test files!');
    console.error('');
    console.error('Please remove [runme] tags from the following files before committing:');
    filesWithRunme.forEach((f) => console.error(`  - ${f}`));
    process.exit(1);
  }

  process.exit(0);
}

main();
