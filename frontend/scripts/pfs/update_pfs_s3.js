#!/usr/bin/env node
/*
  Update probabilistic flakiness stats in a single S3 object while keeping
  ONLY the last 7 days of counters for each test.

  We now record ONLY failures. Pass counters remain zero; fail counters
  accumulate when reRunFailedTests.txt lists a test. This file is produced by
  our retry logic and contains one failing test name per line.

  Expected JSON schema in S3 (ci/pfs.json):
  {
    "test name 1": {
      "2025-08-29": 1,
      "2025-08-28": 2,
      "lastFailedLink": "https://github.com/owner/repo/actions/runs/123456"
    },
    "test name 2": {
      "2025-08-29": 3,
      "lastFailedLink": "https://github.com/owner/repo/actions/runs/123456"
    }
  }

  // On each CI run, this script:
  //   1. Downloads the current JSON stats file.
  //   2. Reads the reRunFailedTests.txt file (provided as the first CLI argument), which lists one failing test per line.
  //   3. Increments the failure count for today's date (YYYY-MM-DD) for each test listed.
  //   4. Writes the updated JSON back to disk (to be uploaded to S3 by the workflow).
  //   5. Note: Pruning of old date buckets (keeping only the last 7 days) is handled by a separate weekly job, not on every run.    
*/

/* eslint-env node */
const fs = require('fs');

const localPfsFile = 'pfs.json';

const todayISO = new Date().toISOString().slice(0, 10); // YYYY-MM-DD

// This version of the script no longer performs S3 I/O directly.
// The workflow must: (1) aws s3 cp pfs.json .  (2) run this script
// (3) aws s3 cp pfs.json s3://bucket/key.  This keeps parity with
// existing aws-cli usage in the CI and removes the SDK dependency.

async function downloadState() {
  try {
    const txt = await fs.promises.readFile(localPfsFile, 'utf8');
    return JSON.parse(txt);
  } catch (err) {
    if (err.code === 'ENOENT') return {};
    throw err;
  }
}

async function uploadState(state) {
  await fs.promises.writeFile(localPfsFile, JSON.stringify(state));
}

function parseFailureList(file) {
  // Each line in reRunFailedTests.txt may still start with browser/time info.
  // Split by ' - ' and keep the trailing segment which is the canonical test name.
  if (!file || typeof file !== 'string' || !fs.existsSync(file)) return [];
  const content = fs.readFileSync(file, 'utf8');
  if (!content) return [];
  return content
    .split(/\r?\n/)
    .filter(line => typeof line === 'string' && Boolean(line.trim()))
    .map(raw => {
      const parts = raw.trim().split(' - ');
      const clean = (parts[parts.length - 1] || '').trim();
      return { name: clean, passed: false };
    });
}

async function main() {
  const tapFile = process.argv[2];
  const runLink = process.argv[3]; // Optional: GitHub Actions run link
  
  if (!tapFile) {
    console.error('Usage: update_pfs_s3.js <tap-file> [run-link]');
    process.exit(1);
  }

  const [state, observations] = await Promise.all([downloadState(), parseFailureList(tapFile)]);

  // Apply updates
  for (const {name} of observations) {
    state[name] = state[name] || {};
    const dayCount = state[name][todayISO] || 0;
    state[name][todayISO] = dayCount + 1;
    
    // Update last failed link if provided
    if (runLink && runLink.trim()) {
      state[name].lastFailedLink = runLink.trim();
    }
  }

  // Optional: log failing tests for visibility
  observations.forEach(o => console.log(o.name));

  await uploadState(state);
}

main().catch(err => {
  console.error(err);
  process.exit(1);
});
