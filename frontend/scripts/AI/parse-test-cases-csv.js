/* eslint-env node */
// Usage: 
//   node scripts/AI/parse-test-cases-csv.js <csv-file-path> [--output-format=json|markdown]
//   node scripts/AI/parse-test-cases-csv.js --get-changed-files [--base-branch=<branch-name>]
// Example: 
//   node scripts/AI/parse-test-cases-csv.js .github/workflows/test-cases.csv --output-format=json
//   node scripts/AI/parse-test-cases-csv.js --get-changed-files [--base-branch=<branch>]
//   (without --base-branch: uses origin/prestaging)

const fs = require('fs');
const path = require('path');
const { execFileSync, execSync } = require('child_process');

// ============================================================================
// CONSTANTS
// ============================================================================

const DEFAULT_BASE_BRANCH = 'origin/prestaging';
const DEFAULT_OUTPUT_FORMAT = 'json';
const OUTPUT_FORMATS = ['json', 'markdown'];
const MIN_CSV_ROWS = 2;
const MODIFIED_LINE_PROXIMITY_THRESHOLD = 15;
const PROJECT_ROOT = path.resolve(__dirname, '../../..');

// Column name mappings for CSV parsing
const COLUMN_MAPPINGS = {
  id: ['ID', 'id', 'Test Case ID'],
  title: ['Title', 'title', 'Test Case Title'],
  steps: ['Steps to Execute', 'Steps', 'steps'],
  expected: ['Expected Results', 'Expected', 'expected'],
  severity: ['Severity', 'severity', 'Priority'],
  feCoverage: ['FE Coverage', 'fe_coverage', 'Coverage Details', 'coverage details'],
  acceptance: ['Acceptance (Yes/No)', 'Acceptance', 'acceptance'],
  prerequisite: ['Pre-requisite', 'Prerequisite', 'prerequisite']
};

// Coverage Details values that mean "covered in frontend" (equivalent to legacy FE Coverage = Yes)
const COVERAGE_DETAILS_FE_COVERED = [
  'Covered in Frontend Test',
  'Covered in Frontend test and Not covered in BE Test',
  'Covered in Both Backend and Frontend Tests'
];

const REQUIRED_COLUMNS = ['id', 'title', 'severity', 'feCoverage'];

// Git-related patterns
const COMPONENT_FILE_PATTERN = /^frontend\/app\/components\/(.+?)\/(?:component\.js|template\.hbs)$/;
const VALID_BRANCH_RE = /^[a-zA-Z0-9/_.@-]+$/;

// ============================================================================
// ARGUMENT PARSING
// ============================================================================

/**
 * Parse command line arguments
 * @returns {Object} Parsed arguments with csvFilePath, outputFormat, getChangedFiles, baseBranch
 */
function parseArguments() {
  const args = process.argv.slice(2);
  const result = {
    csvFilePath: null,
    outputFormat: DEFAULT_OUTPUT_FORMAT,
    getChangedFiles: false,
    baseBranch: DEFAULT_BASE_BRANCH,
    baseBranchExplicit: false
  };

  for (const arg of args) {
    if (arg === '--get-changed-files') {
      result.getChangedFiles = true;
    } else if (arg.startsWith('--base-branch=')) {
      result.baseBranch = arg.split('=')[1];
      result.baseBranchExplicit = true;
    } else if (arg.startsWith('--output-format=')) {
      const format = arg.split('=')[1];
      if (OUTPUT_FORMATS.includes(format)) {
        result.outputFormat = format;
      } else {
        console.warn(`Warning: Invalid output format '${format}'. Using default: ${DEFAULT_OUTPUT_FORMAT}`);
      }
    } else if (!arg.startsWith('--')) {
      result.csvFilePath = arg;
    }
  }

  return result;
}

// ============================================================================
// CSV PARSING
// ============================================================================

/**
 * Parse CSV file and extract test cases (handles multi-line fields)
 * @param {string} filePath - Path to CSV file
 * @returns {Array<Object>} Array of test case objects
 * @throws {Error} If file cannot be read or parsed
 */
function parseCSV(filePath) {
  const content = fs.readFileSync(filePath, 'utf-8');
  const rows = parseCSVWithMultiline(content);
  
  if (rows.length < MIN_CSV_ROWS) {
    throw new Error('CSV file must have at least a header row and one data row');
  }

  const headers = rows[0].map(h => h.trim());
  const columnMap = buildColumnMap(headers);
  validateRequiredColumns(columnMap);
  
  return extractTestCases(rows.slice(1), columnMap);
}

/**
 * Build column index mapping from headers
 * @param {Array<string>} headers - CSV header row
 * @returns {Object} Map of column names to indices
 */
function buildColumnMap(headers) {
  const columnMap = {};
  for (const [key, possibleNames] of Object.entries(COLUMN_MAPPINGS)) {
    columnMap[key] = findColumnIndex(headers, possibleNames);
  }
  return columnMap;
}

/**
 * Validate that all required columns are present
 * @param {Object} columnMap - Column index mapping
 * @throws {Error} If required columns are missing
 */
function validateRequiredColumns(columnMap) {
  const missingColumns = REQUIRED_COLUMNS.filter(col => columnMap[col] === -1);
  if (missingColumns.length > 0) {
    throw new Error(`Missing required columns: ${missingColumns.join(', ')}`);
  }
}

/**
 * Extract test cases from data rows
 * @param {Array<Array<string>>} dataRows - CSV data rows (excluding header)
 * @param {Object} columnMap - Column index mapping
 * @returns {Array<Object>} Array of test case objects
 */
function extractTestCases(dataRows, columnMap) {
  const testCases = [];
  
  for (const row of dataRows) {
    if (isEmptyRow(row)) continue;
    
    const normalizedRow = normalizeRowLength(row, Object.keys(COLUMN_MAPPINGS).length);
    const testCase = buildTestCase(normalizedRow, columnMap);
    
    if (isValidTestCase(testCase)) {
      testCases.push(testCase);
    }
  }
  
  return testCases;
}

/**
 * Check if a row is empty
 * @param {Array<string>} row - CSV row
 * @returns {boolean} True if row is empty
 */
function isEmptyRow(row) {
  return !row || row.every(cell => !cell || cell.trim() === '');
}

/**
 * Normalize row length by padding with empty strings
 * @param {Array<string>} row - CSV row
 * @param {number} expectedLength - Expected number of columns
 * @returns {Array<string>} Normalized row
 */
function normalizeRowLength(row, expectedLength) {
  const normalized = [...row];
  while (normalized.length < expectedLength) {
    normalized.push('');
  }
  return normalized;
}

/**
 * Build a test case object from a CSV row
 * @param {Array<string>} row - CSV row
 * @param {Object} columnMap - Column index mapping
 * @returns {Object} Test case object
 */
function buildTestCase(row, columnMap) {
  const acceptanceValue = getValue(row, columnMap.acceptance, '').trim();
  
  return {
    id: getValue(row, columnMap.id, '').trim(),
    title: getValue(row, columnMap.title, '').trim(),
    steps: cleanHTML(getValue(row, columnMap.steps, '').trim()),
    expected: cleanHTML(getValue(row, columnMap.expected, '').trim()),
    severity: getValue(row, columnMap.severity, '').trim(),
    feCoverage: getValue(row, columnMap.feCoverage, '').trim(),
    acceptance: acceptanceValue,
    isAcceptance: acceptanceValue.toLowerCase() === 'yes',
    prerequisite: getValue(row, columnMap.prerequisite, '').trim()
  };
}

/**
 * Check if a test case has required fields
 * @param {Object} testCase - Test case object
 * @returns {boolean} True if test case is valid
 */
function isValidTestCase(testCase) {
  return testCase.id && testCase.title;
}

/**
 * Parse CSV content handling multi-line quoted fields
 * @param {string} content - CSV file content
 * @returns {Array<Array<string>>} Array of rows, each row is an array of fields
 */
function parseCSVWithMultiline(content) {
  const rows = [];
  let currentRow = [];
  let currentField = '';
  let inQuotes = false;
  let i = 0;

  while (i < content.length) {
    const char = content[i];
    const nextChar = content[i + 1];

    if (char === '"') {
      if (inQuotes && nextChar === '"') {
        // Escaped quote inside quoted field
        currentField += '"';
        i += 2;
        continue;
      } else {
        // Toggle quote state
        inQuotes = !inQuotes;
        i++;
        continue;
      }
    }

    if (char === ',' && !inQuotes) {
      // Field separator
      currentRow.push(currentField);
      currentField = '';
      i++;
      continue;
    }

    if ((char === '\n' || char === '\r') && !inQuotes) {
      // Row separator (outside quotes)
      if (currentField || currentRow.length > 0) {
        currentRow.push(currentField);
        if (currentRow.some(f => f.trim() !== '')) {
          rows.push(currentRow);
        }
        currentRow = [];
        currentField = '';
      }
      // Skip \r\n combination
      if (char === '\r' && nextChar === '\n') {
        i += 2;
      } else {
        i++;
      }
      continue;
    }

    // Regular character
    currentField += char;
    i++;
  }

  // Add last field and row if any
  if (currentField || currentRow.length > 0) {
    currentRow.push(currentField);
    if (currentRow.some(f => f.trim() !== '')) {
      rows.push(currentRow);
    }
  }

  return rows;
}

/**
 * Find column index by trying multiple possible names
 * @param {Array<string>} headers - CSV header row
 * @param {Array<string>} possibleNames - Possible column names to match
 * @returns {number} Column index, or -1 if not found
 */
function findColumnIndex(headers, possibleNames) {
  for (const name of possibleNames) {
    const index = headers.findIndex(h => h.toLowerCase() === name.toLowerCase());
    if (index !== -1) return index;
  }
  return -1;
}

/**
 * Get value from row array safely
 * @param {Array<string>} row - CSV row
 * @param {number} index - Column index
 * @param {string} defaultValue - Default value if index is invalid
 * @returns {string} Cell value or default
 */
function getValue(row, index, defaultValue = '') {
  if (index === -1 || index >= row.length) return defaultValue;
  return row[index] || defaultValue;
}

/**
 * Clean HTML tags from text
 * @param {string} text - Text potentially containing HTML
 * @returns {string} Cleaned text
 */
function cleanHTML(text) {
  if (!text) return '';
  
  return text
    .replace(/<br\s*\/?>/gi, '\n')
    .replace(/<\/p>/gi, '\n')
    .replace(/<p>/gi, '')
    .replace(/<\/?ul>/gi, '')
    .replace(/<\/?li>/gi, '\n- ')
    .replace(/<[^>]+>/g, '')
    .replace(/&amp;/g, '&')
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .replace(/&quot;/g, '"')
    .replace(/&#39;/g, "'")
    .trim();
}

// ============================================================================
// GIT OPERATIONS
// ============================================================================

/**
 * Get changed frontend files from git diff
 * @param {string} baseBranch - Base branch to compare against
 * @returns {Array<string>} Array of changed file paths
 */
function getChangedFrontendFiles(baseBranch = DEFAULT_BASE_BRANCH) {
  if (!VALID_BRANCH_RE.test(baseBranch)) {
    throw new Error(`Invalid base branch name: '${baseBranch}'. Only alphanumeric characters, '/', '.', '_', '@', and '-' are allowed.`);
  }

  try {
    const output = execFileSync('git', ['diff', `${baseBranch}...HEAD`, '--name-only'], {
      encoding: 'utf-8',
      cwd: PROJECT_ROOT
    });

    return output
      .split('\n')
      .map(line => line.trim())
      .filter(line => line.length > 0 && line.startsWith('frontend/') && /\.(js|ts|hbs)$/.test(line));
  } catch (error) {
    // If git command fails (e.g., branch doesn't exist), return empty array
    if (isGitFatalError(error)) {
      console.warn(`Warning: git diff failed for base branch '${baseBranch}'. Returning empty file list.`);
      return [];
    }
    throw error;
  }
}

/**
 * Check if error is a git fatal error
 * @param {Error} error - Error object
 * @returns {boolean} True if error is a git fatal error
 */
function isGitFatalError(error) {
  return error.status === 128 || error.message.includes('fatal');
}

/**
 * Extract component paths from changed files
 * Converts file paths like:
 *   frontend/app/components/module-tickets/details/component.js
 *   frontend/app/components/ui-components/attach-files/template.hbs
 * To component paths like:
 *   module-tickets/details
 *   ui-components/attach-files
 * 
 * @param {Array<string>} changedFiles - Array of changed file paths
 * @returns {Array<string>} Array of unique component paths
 */
function extractComponentPaths(changedFiles) {
  const componentPaths = new Set();
  
  for (const filePath of changedFiles) {
    const match = filePath.match(COMPONENT_FILE_PATTERN);
    if (match) {
      componentPaths.add(match[1]);
    }
  }
  
  return Array.from(componentPaths).sort();
}

/**
 * Get file changes with line numbers and code context
 * @param {string} baseBranch - Base branch to compare against
 * @param {Array<string>} changedFiles - Array of changed file paths
 * @returns {Object} Object mapping file paths to their changes
 */
function getFileChangesWithLines(baseBranch, changedFiles) {
  const fileChanges = {};
  
  for (const filePath of changedFiles) {
    try {
      const changes = getDiffForFile(baseBranch, filePath);
      if (hasChanges(changes)) {
        fileChanges[filePath] = changes;
      }
    } catch (error) {
      if (!isGitFatalError(error)) {
        console.error(`Warning: Could not get diff for ${filePath}: ${error.message}`);
      }
    }
  }
  
  return fileChanges;
}

/**
 * Get diff for a specific file
 * @param {string} baseBranch - Base branch to compare against
 * @param {string} filePath - File path to get diff for
 * @returns {Object} Parsed diff information
 */
function getDiffForFile(baseBranch, filePath) {
  const command = `git diff ${baseBranch}...HEAD --unified=3 -- "${filePath}"`;
  const diffOutput = execSync(command, { 
    encoding: 'utf-8',
    cwd: PROJECT_ROOT
  });
  
  if (!diffOutput.trim()) {
    return createEmptyChanges();
  }
  
  return parseDiffForFile(diffOutput, filePath);
}

/**
 * Create an empty changes object
 * @returns {Object} Empty changes object
 */
function createEmptyChanges() {
  return {
    addedLines: [],
    removedLines: [],
    modifiedLines: [],
    codeContext: { added: [], removed: [], modified: [] }
  };
}

/**
 * Check if changes object has any changes
 * @param {Object} changes - Changes object
 * @returns {boolean} True if there are any changes
 */
function hasChanges(changes) {
  return changes.addedLines.length > 0 || 
         changes.removedLines.length > 0 || 
         changes.modifiedLines.length > 0;
}

/**
 * Parse git diff output to extract line numbers and code changes
 * @param {string} diffOutput - Git diff output
 * @param {string} filePath - File path being analyzed
 * @returns {Object} Object with addedLines, removedLines, modifiedLines, and codeContext
 */
function parseDiffForFile(diffOutput) {
  const lines = diffOutput.split('\n');
  const addedLines = [];
  const removedLines = [];
  const codeContext = {
    added: [],
    removed: [],
    modified: []
  };
  
  let oldLineNumber = null;
  let newLineNumber = null;
  let inHunk = false;
  
  for (let i = 0; i < lines.length; i++) {
    const line = lines[i];
    
    // Detect hunk header: @@ -old_start,old_count +new_start,new_count @@
    const hunkMatch = line.match(/^@@ -(\d+)(?:,(\d+))? \+(\d+)(?:,(\d+))? @@/);
    if (hunkMatch) {
      inHunk = true;
      oldLineNumber = parseInt(hunkMatch[1]);
      newLineNumber = parseInt(hunkMatch[3]);
      continue;
    }
    
    // Detect end of diff (next file or end)
    if (line.startsWith('diff --git') && i > 0) {
      break;
    }
    
    if (!inHunk) continue;
    
    // Parse diff lines
    if (line.startsWith('+') && !line.startsWith('+++')) {
      processAddedLine(line, newLineNumber, addedLines, codeContext);
      newLineNumber++;
    } else if (line.startsWith('-') && !line.startsWith('---')) {
      processRemovedLine(line, oldLineNumber, removedLines, codeContext);
      oldLineNumber++;
    } else if (line.startsWith(' ')) {
      // Context line (unchanged) - increment both counters
      oldLineNumber++;
      newLineNumber++;
    }
    // Note: '\' lines (no newline marker) are ignored
  }
  
  const { modifiedPairs, usedIndices } = identifyModifiedLines(addedLines, removedLines);
  
  return {
    addedLines: addedLines
      .filter((_, idx) => !usedIndices.added.has(idx))
      .map(l => l.lineNumber),
    removedLines: removedLines
      .filter((_, idx) => !usedIndices.removed.has(idx))
      .map(l => l.lineNumber),
    modifiedLines: modifiedPairs.map(p => p.lineNumber),
    codeContext: {
      ...codeContext,
      modified: modifiedPairs.map(p => ({
        line: p.lineNumber,
        oldCode: p.oldCode,
        newCode: p.newCode
      }))
    }
  };
}

/**
 * Process an added line from diff
 * @param {string} line - Diff line starting with '+'
 * @param {number} lineNumber - Current line number
 * @param {Array<Object>} addedLines - Array to add to
 * @param {Object} codeContext - Code context object to update
 */
function processAddedLine(line, lineNumber, addedLines, codeContext) {
  const code = line.substring(1);
  if (code.trim() !== '') {
    addedLines.push({ lineNumber, code });
    codeContext.added.push({ line: lineNumber, code: code.trim() });
  }
}

/**
 * Process a removed line from diff
 * @param {string} line - Diff line starting with '-'
 * @param {number} lineNumber - Current line number
 * @param {Array<Object>} removedLines - Array to add to
 * @param {Object} codeContext - Code context object to update
 */
function processRemovedLine(line, lineNumber, removedLines, codeContext) {
  const code = line.substring(1);
  if (code.trim() !== '') {
    removedLines.push({ lineNumber, code });
    codeContext.removed.push({ line: lineNumber, code: code.trim() });
  }
}

/**
 * Identify modified lines by matching nearby added/removed lines
 * @param {Array<Object>} addedLines - Array of added lines
 * @param {Array<Object>} removedLines - Array of removed lines
 * @returns {Object} Object with modifiedPairs and usedIndices
 */
function identifyModifiedLines(addedLines, removedLines) {
  const modifiedPairs = [];
  const usedRemovedIndices = new Set();
  const usedAddedIndices = new Set();
  
  for (let removedIdx = 0; removedIdx < removedLines.length; removedIdx++) {
    if (usedRemovedIndices.has(removedIdx)) continue;
    
    const removed = removedLines[removedIdx];
    const nearbyAdded = findNearbyAddedLine(
      removed, 
      addedLines, 
      usedAddedIndices
    );
    
    if (nearbyAdded) {
      const addedIdx = addedLines.findIndex(a => a.lineNumber === nearbyAdded.lineNumber);
      modifiedPairs.push({
        lineNumber: nearbyAdded.lineNumber,
        oldCode: removed.code.trim(),
        newCode: nearbyAdded.code.trim()
      });
      usedRemovedIndices.add(removedIdx);
      usedAddedIndices.add(addedIdx);
    }
  }
  
  return {
    modifiedPairs,
    usedIndices: { added: usedAddedIndices, removed: usedRemovedIndices }
  };
}

/**
 * Find a nearby added line that likely represents a modification
 * @param {Object} removed - Removed line object
 * @param {Array<Object>} addedLines - Array of added lines
 * @param {Set<number>} usedIndices - Set of already used indices
 * @returns {Object|null} Nearby added line or null
 */
function findNearbyAddedLine(removed, addedLines, usedIndices) {
  return addedLines.find((added, addedIdx) => {
    if (usedIndices.has(addedIdx)) return false;
    
    const lineDiff = Math.abs(added.lineNumber - removed.lineNumber);
    const isNearby = lineDiff <= MODIFIED_LINE_PROXIMITY_THRESHOLD;
    const hasContent = removed.code.trim() !== '' && added.code.trim() !== '';
    const notComments = !removed.code.trim().startsWith('//') && 
                        !added.code.trim().startsWith('//');
    
    return isNearby && hasContent && notComments;
  });
}

// ============================================================================
// TEST CASE FILTERING
// ============================================================================

/**
 * Whether the coverage value indicates frontend coverage (legacy "FE Coverage = Yes" or new "Coverage Details" frontend options).
 * @param {string} value - Raw value from FE Coverage or Coverage Details column
 * @returns {boolean} True if covered in frontend tests
 */
function isFeCovered(value) {
  const v = (value || '').trim();
  if (!v) return false;
  if (v.toLowerCase() === 'yes') return true;
  return COVERAGE_DETAILS_FE_COVERED.some(
    opt => v.toLowerCase() === opt.toLowerCase()
  );
}

/**
 * Filter test cases based on criteria
 * @param {Array<Object>} testCases - Array of test case objects
 * @returns {Array<Object>} Filtered test cases
 */
function filterTestCases(testCases) {
  return testCases.filter(testCase => {
    const feCoverageValue = testCase.feCoverage?.trim() || '';
    const severity = testCase.severity?.toLowerCase().trim() || '';

    const hasFeCoverage = isFeCovered(feCoverageValue);
    const hasHighSeverity = severity === 'critical' || severity === 'high';
    const isAcceptanceTest = testCase.isAcceptance === true;

    return hasFeCoverage && (hasHighSeverity || isAcceptanceTest);
  });
}

// ============================================================================
// OUTPUT FORMATTING
// ============================================================================

/**
 * Output as JSON
 * @param {Array<Object>} filteredCases - Filtered test cases
 * @returns {string} JSON string
 */
function outputJSON(filteredCases) {
  return JSON.stringify({
    total: filteredCases.length,
    testCases: filteredCases
  }, null, 2);
}

/**
 * Output as Markdown summary
 * @param {Array<Object>} filteredCases - Filtered test cases
 * @returns {string} Markdown string
 */
function outputMarkdown(filteredCases) {
  let md = `# Test Cases Summary\n\n`;
  md += `**Total Test Cases**: ${filteredCases.length}\n\n`;
  md += `## Test Cases\n\n`;
  
  filteredCases.forEach((tc, index) => {
    md += `### ${index + 1}. ${tc.id}: ${tc.title}\n\n`;
    md += `- **Severity**: ${tc.severity}\n`;
    md += `- **FE Coverage**: ${tc.feCoverage}\n`;
    md += `- **Acceptance**: ${tc.acceptance || 'N/A'}\n\n`;
  });
  
  return md;
}

/**
 * Print summary statistics to stderr
 * @param {Array<Object>} allTestCases - All parsed test cases
 * @param {Array<Object>} filteredTestCases - Filtered test cases
 */
function printSummary(allTestCases, filteredTestCases) {
  const acceptanceCount = filteredTestCases.filter(tc => tc.isAcceptance).length;
  console.error(`\n✅ Parsed ${allTestCases.length} total test cases`);
  console.error(`✅ Filtered to ${filteredTestCases.length} test cases (FE Coverage / Coverage Details = frontend covered, Severity=Critical/High or Acceptance=Yes)`);
  if (acceptanceCount > 0) {
    console.error(`   📋 Including ${acceptanceCount} acceptance test(s)`);
  }
}

// ============================================================================
// MAIN EXECUTION
// ============================================================================

/**
 * Handle --get-changed-files command
 * @param {string} baseBranch - Base branch to compare against
 */
function handleGetChangedFiles(baseBranch) {
  try {
    const changedFiles = getChangedFrontendFiles(baseBranch);
    const componentPaths = extractComponentPaths(changedFiles);
    const fileChanges = getFileChangesWithLines(baseBranch, changedFiles);
    
    console.log(JSON.stringify({ 
      changedFiles,
      componentPaths,
      fileChanges
    }, null, 2));
    process.exit(0);
  } catch (error) {
    console.error(`Error getting changed files: ${error.message}`);
    process.exit(1);
  }
}

/**
 * Validate CSV file path
 * @param {string} csvFilePath - CSV file path
 * @returns {string} Absolute path to CSV file
 * @throws {Error} If file path is invalid or file doesn't exist
 */
function validateCsvFilePath(csvFilePath) {
  if (!csvFilePath) {
    throw new Error('CSV file path is required');
  }
  
  const absolutePath = path.isAbsolute(csvFilePath) 
    ? csvFilePath 
    : path.resolve(process.cwd(), csvFilePath);
  
  if (!fs.existsSync(absolutePath)) {
    throw new Error(`CSV file not found: ${absolutePath}`);
  }
  
  return absolutePath;
}

/**
 * Main execution function
 */
function main() {
  const args = parseArguments();
  
  // Handle --get-changed-files command
  if (args.getChangedFiles) {
    const baseBranch = args.baseBranchExplicit ? args.baseBranch : DEFAULT_BASE_BRANCH;
    handleGetChangedFiles(baseBranch);
    return;
  }
  
  // Validate and process CSV file
  try {
    const csvFilePath = validateCsvFilePath(args.csvFilePath);
    const allTestCases = parseCSV(csvFilePath);
    const filteredTestCases = filterTestCases(allTestCases);
    
    // Output results
    if (args.outputFormat === 'markdown') {
      console.log(outputMarkdown(filteredTestCases));
    } else {
      console.log(outputJSON(filteredTestCases));
    }
    
    printSummary(allTestCases, filteredTestCases);
  } catch (error) {
    console.error(`Error: ${error.message}`);
    if (error.message.includes('CSV file path is required')) {
      console.error('Usage: node scripts/AI/parse-test-cases-csv.js <csv-file-path> [--output-format=json|markdown]');
    }
    process.exit(1);
  }
}

// Run main function
main();
