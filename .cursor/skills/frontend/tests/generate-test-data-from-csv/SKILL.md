---
name: generate-test-data-from-csv
description: Extracts Frontend test cases from a CSV sheet and maps them to components. Use ONLY when invoked by the Extract Test Cases from CSV command.
---

# Generate Test Data from CSV

This skill extracts test cases from a CSV sheet and maps them to components, generating test data organized by component with grouped test cases ready for test generation.

## Invocation policy (command-only)

**Use this skill ONLY when the user has run the Cursor command "Extract Test Cases from CSV"** (`.cursor/commands/extract-test-cases-from-csv.md`). Do **not** use this skill in response to general chat or ad-hoc requests (e.g. "extract test cases from this CSV", "map CSV to components"). In those cases, tell the user to run the **Extract Test Cases from CSV** command instead.

## When to Use

Use this skill when:
- The user has run the **Extract Test Cases from CSV** command and you are executing that command’s instructions
- You need to: (1) generate test cases from a CSV specification sheet, (2) map test cases to frontend components, (3) create test data organized by component, (4) produce output ready for the **Generate Frontend Tests** command

**This is a separate workflow** that should be completed BEFORE using the **Generate Frontend Tests** command (frontend-test-router skill).

## Instructions

### CRITICAL REQUIREMENTS

1. **ALWAYS ask the user for the PR base branch and WAIT for their response** before running the changed-files script (Step 2.5). Do NOT run `--get-changed-files` until the user has answered.
2. **ALWAYS run the changed files script** (Step 3.1) after you have the base branch, before mapping test cases
3. **ONLY map tests to components EXACTLY listed in the `componentPaths` array** - DO NOT use parent components unless they are also in the list
4. **DEEPLY ANALYZE each component's PURPOSE** before mapping - understand what it DOES, not just what it contains

### Workflow

### Step 1: Request CSV File

1. If the user has not yet provided a CSV file, ask once for the test specification CSV sheet for this PR (when run via the **Generate Test Data from CSV** command, the command may have already prompted).
2. Do not proceed until the file is provided.

### Step 2: Parse CSV File

Once the file is provided:

1. **Use the parsing script** to extract test cases:
   ```bash
   cd frontend && node scripts/AI/parse-test-cases-csv.js <path-to-csv-file> --output-format=json
   ```
   (Script path from repo root: `frontend/scripts/AI/parse-test-cases-csv.js`)
   
   The script will:
   - Parse the CSV file and extract all test cases
   - Extract the following columns automatically:
     - **ID**: Test case ID (e.g., TC-61783068)
     - **Title**: Test case title
     - **Steps to Execute**: Actionable steps
     - **Expected Results**: Expected outcomes
     - **Acceptance (Yes/No)**: Whether this is an acceptance test
     - **FE Coverage**: Must be "Yes" to include
     - **Severity**: Must be "Critical" or "High" to include
   - Filter test cases automatically:
     - Include only rows where `FE Coverage` = "Yes" AND `Severity` = "Critical" or "High"
     - Exclude all other rows
   - Output JSON format with all filtered test cases

2. **Parse the JSON output** from the script to get the filtered test cases array

### Step 2.5: Request PR Base Branch (MANDATORY – do not skip)

**You MUST have the user's base branch answer before running the changed-files script.** When run via the **Generate Test Data from CSV** command, the command may have already prompted for this.

1. If not yet provided: ask once for the PR base branch (e.g. prestaging, main; reply "default" or "prestaging" for origin/prestaging).
2. Do not run `--get-changed-files` until you have the answer. Do not proceed to Step 3.1 until you have it.

### Step 3: Map Test Cases to Components

**🚨 CRITICAL**: The most common mistake is mapping tests to the wrong component. Follow this process carefully. **You must have completed Step 2.5 and received the user's base branch answer before running 3.1.**

#### 3.1 Identify Changed Components

**MANDATORY**: Run the script to get changed files only **after** you have the user's base branch from Step 2.5. If you have not yet asked for the base branch or are still waiting for the user's reply, do not run the script—ask and wait first. The script compares the current branch against that base branch.

1. **Use the base branch from Step 2.5** (you must have already asked and received the user's response).
2. Run the script:
   - If the user provided a base branch (e.g. "prestaging" or "main"): use `--base-branch=origin/<branch>` (prefix with `origin/` if the user did not).
   - If the user is not sure or chose default: omit `--base-branch` (script uses `origin/prestaging`).

```bash
# User provided base branch (e.g. prestaging):
cd frontend && node scripts/AI/parse-test-cases-csv.js --get-changed-files --base-branch=origin/prestaging

# Default (origin/prestaging):
cd frontend && node scripts/AI/parse-test-cases-csv.js --get-changed-files
```

(Script: `frontend/scripts/AI/parse-test-cases-csv.js`. Base branch: `--base-branch=` if passed, otherwise `origin/prestaging`.)

Output includes:
- `changedFiles`: All changed frontend file paths
- `componentPaths`: Extracted component paths from changed files
- `fileChanges`: Object mapping file paths to their changes, including:
  - `addedLines`: Array of line numbers where code was added
  - `removedLines`: Array of line numbers where code was removed
  - `modifiedLines`: Array of line numbers where code was modified
  - `codeContext`: Object with `added`, `removed`, and `modified` arrays containing actual code snippets with line numbers

**CRITICAL**: Only map tests to components **EXACTLY** listed in `componentPaths`. DO NOT use parent components unless they are also in the list.
     - Example: If `ui-components/attach-files/list-files` is listed but `ui-components/attach-files` is NOT, you must use `ui-components/attach-files/list-files` or find another component from the list.

#### 3.2 Analyze Component Changes

**🚨 MANDATORY**: You MUST analyze ALL components in `componentPaths`, regardless of whether tests will be mapped to them.

**For EACH component in `componentPaths`, analyze what changed**:

1. **Extract change information from `fileChanges`**:
   - Find all files for this component in `fileChanges`:
     - `frontend/app/components/[component-path]/component.js`
     - `frontend/app/components/[component-path]/template.hbs`
   - For each file, examine:
     - **Added code**: What new functionality was added? (from `codeContext.added`)
     - **Removed code**: What functionality was removed? (from `codeContext.removed`)
     - **Modified code**: What existing functionality was changed? (from `codeContext.modified`)
     - **Line numbers**: Where in the file did changes occur?

2. **Create Change Summary**:
   ```
   Component: [path]
   Files Changed: [list of files: component.js, template.hbs, etc.]
   Changes Made:
   - Added: [summary of new functionality/features added]
   - Modified: [summary of existing functionality that was changed]
   - Removed: [summary of functionality that was removed]
   Key Change Areas: [list of specific areas modified, e.g., "validation logic", "form submission", "event handlers"]
   ```

#### 3.3 Deep Component Analysis

**🚨 MANDATORY**: You MUST perform deep analysis for ALL components in `componentPaths`, even if no tests will be mapped to them. This ensures complete understanding of all changes.

**For EACH component in `componentPaths`, read and analyze BOTH files**:

1. **Read `component.js`** - Document:
   - **Primary responsibility**: What is this component's main job?
   - **Actions defined**: What user interactions does it handle?
   - **Services injected**: What external services does it use?
   - **Data it manages**: What state/models does it own?
   - **Validation logic**: Does it validate anything?
   - **Form submission**: Does it submit data anywhere?
   - **Cross-reference with changes**: Which of these areas were modified based on the change summary?

2. **Read `template.hbs`** - Document:
   - **UI elements**: What does it render?
   - **User inputs**: What can users interact with?
   - **Child components**: What components does it use?
   - **Event handlers**: What actions are bound to UI elements?
   - **Conditional rendering**: What conditions control visibility?
   - **Cross-reference with changes**: Which of these areas were modified based on the change summary?

3. **Create Component Responsibility Summary**:
   ```
   Component: [path]
   Primary Purpose: [one sentence describing what this component DOES]
   Handles: [list of user actions/workflows this component owns]
   Delegates to: [child components and what they handle]
   Data Flow: [where data comes from, where it goes]
   Interactive Elements: All user-interactable UI elements (buttons, inputs, links, dropdowns, etc.) in the component
   Changes in This PR: [summary from Step 3.2 - what was actually changed]
   ```

#### 3.4 Analyze Component Relationships

**Build a relationship map** by examining how components connect:

1. **Parent-Child Hierarchy**:
   - Analyze component paths to determine hierarchy:
     - `module-tickets/details` (parent)
     - `module-tickets/details/attachments-widget` (child of details)
     - `module-tickets/details/attachments-widget/preview` (child of attachments-widget)
   - Which components render other components?
   - Look for `<ComponentName>` or `{{component` in templates

2. **Data Flow**:
   - Where is data created/modified vs where is it displayed?
   - Which component OWNS the action vs which component SHOWS the result?

3. **Responsibility Boundaries**:
   - Parent component: Often handles form state, validation, submission
   - Child component: Often handles specific UI rendering, display logic
   - Identify which component OWNS each functionality

#### 3.5 Map Test Cases to Components
**Think very carefully**
**For each test case**:

1. **Extract the core action being tested**:
   - What is the PRIMARY user action? (create, edit, delete, validate, submit, etc.)
   - What is the expected BEHAVIOR? (error shown, data saved, UI updated, etc.)

2. **Match action to component changes and responsibility**:
   - **FIRST**: Check which components have changes that relate to this test case's action
     - Review the "Changes Made" summary from Step 3.2
     - Review all the data from steps 3.3 and 3.4 carefully, especially "Component Responsibility Summary" and "Responsibility Boundaries"
   - **THEN**: Find the component whose PRIMARY PURPOSE includes handling this action and **can simulate the full workflow**
   - **PRIORITIZE**: Components that have relevant changes AND own the functionality
   - Do NOT map to a child component if the parent OWNS the functionality

3. **Verify the mapping**:
   - Does this component have the actions/handlers needed for this test?
   - Does this component have changes related to this test case's functionality?
   - Can this component's test file simulate the full workflow?
   - Is there a more appropriate component that OWNS this functionality AND has relevant changes?

#### 3.6 Determine Test Type

For each test case:
- Check `Acceptance (Yes/No)` field:
  - If "Yes" → Acceptance test (map to highest-level component that owns the full workflow)
  - If "No" or empty → Integration test (map to component that owns the specific functionality)

#### 3.7 Group Related Test Cases

After mapping, group test cases that:
- Test the **same user flow** 
- Share **similar setup/teardown**
- Test **related functionality**
- Can be **efficiently tested together**

**Keep separate if**:
- Test case has unique setup requirements
- Test case tests a distinct user flow
- Test case requires different test data
- Test case size would become too large (> 70 lines)

**CRITICAL**: Dont duplicate tests in between groups. A test id should not be present in more than one test title

#### 3.8 Create Mapping Structure
```
{
  acceptanceTests: Array<{
    componentPath: string,
    testCases: Array<{ title, stepsToExecute, assertions }>
  }>,
  integrationTests: Array<{
    componentPath: string,
    testCases: Array<{ title, stepsToExecute, assertions }>
  }>
}
```

### Step 4: Generate Test Data Files

Create two MD files in the skills test-data folder:
1. `.cursor/skills/frontend/tests/.temp/test-cases-mapping.md` - Test cases mapping
2. `.cursor/skills/frontend/tests/.temp/component-analysis.md` - Component analysis summary

**🚨 MANDATORY**: 
- The test data file MUST include an **Overview section** listing ALL changed components with their test mapping status
- The PR analysis file MUST include **Component Analysis Summary** for ALL components from `componentPaths` (not just those with tests)

**Test Title Generation Rules**:

1. **Test Title Format**: Use format `[test-id: IDs] Title` from CSV
   - IDs should be numeric only (e.g., `61783068`, not `TC-61783068`)
   - When multiple test cases are combined: `[test-id: 61783068, 61783101, 61783102]`

2. **FCT Tag Consideration**:
      - `[FCT]` is added if the test does NOT contribute to code coverage (additional tests validating multiple user-input combinations beyond basic coverage needs)
      - Format with FCT: `test('[test-id: 61783068, 61783101][FCT] Title', ...)`
      - Format without FCT: `test('[test-id: 61783068, 61783101] Title', ...)`
      
      ***FCT Tag Decision Criteria***:
      
      Add `[FCT]` tag when the test:
      - Tests multiple input combinations of the same functionality (e.g., different file types, different sizes, different counts)
      - Validates multiple scenarios that exercise the same code path with different inputs
      - Tests edge cases or boundary conditions beyond basic functionality
      - Groups multiple related test cases that test variations of the same feature
      
      Do NOT add `[FCT]` tag when the test:
      - Tests core/basic functionality that must be covered (e.g., basic upload, basic remove)
      - Tests a single, distinct user flow or feature
      - Tests critical business logic that needs code coverage
      
      ***Decision Process***:
      1. Does this test validate multiple input combinations of the same functionality? → YES = FCT
      2. Does this test exercise the same code path with different inputs? → YES = FCT
      3. Is this a core functionality test that must be covered? → YES = NOT FCT
      4. Is this a single, distinct user flow? → YES = NOT FCT

3. **Assertion Format Rules**:
   - Each assertion MUST include the test ID in the format `(TC-XXXXX)` at the end
   - Extract assertions from the "Expected Results" field in the CSV
   - Each distinct expected result should be a separate assertion
   - Use the full test ID format with "TC-" prefix in assertions (unlike test titles which use numeric only)

**File Formats**:

**component-analysis.md**:
```markdown
# PR Component Analysis

Generated from CSV sheet: [filename]
Generated on: [timestamp]

## Component Analysis Summary

### Component: [component-path]
- **Primary Purpose**: [what this component does]
- **Handles**: [list of user actions/workflows this component owns]
- **Delegates to**: [child components and what they handle]
- **Data Flow**: [where data comes from, where it goes]
- **Interactive Elements**: All user-interactable UI elements (buttons, inputs, links, dropdowns, etc.) in the component
- **Changes in This PR**:
   - Added: [summary of new functionality]
   - Modified: [summary of changed functionality]
   - Removed: [summary of removed functionality]

[Repeat for ALL components in componentPaths]
```

## Component Relationship Summary

Add a short summary of how various components changed in the PR are connected to each other and their responsibility boundaries from step 3.4.

**test-cases-mapping.md**:
```markdown
# Test Cases Mapping

Generated from CSV sheet: [filename]
Generated on: [timestamp]

> 📋 **Component Analysis**: See [component-analysis.md](./component-analysis.md) for detailed component analysis.

## Integration Tests

### Component: [component-path]

**Test Title**: `[test-id: 1001] Test title here`

**Steps to Execute**:
1. Step one
2. Step two

**Assertions**:
- Assertion one (TC-1001)
- Assertion two (TC-1001)

## Acceptance Tests

### Component: [component-path]

**Test Title**: `[test-id: 2001] Test title here`
...
```

### Step 5: Present to User for Review

After generating the MD files, present:

```
✅ TEST DATA GENERATED FROM CSV

📄 Files: 
   - .cursor/skills/frontend/tests/.temp/test-cases-mapping.md
   - .cursor/skills/frontend/tests/.temp/component-analysis.md

📊 Summary:
   - Total test cases: X
   - Components mapped: Y
   - Test groups created: Z
   - Components: [list of component paths with tests]

📋 Test Organization:
   - Integration tests: [count]
   - Acceptance tests: [count]
   - Grouped test cases: [count]
   - Individual test cases: [count]

📝 Components Without Test Cases:
   - [component-path-1]: [short reason]
   - [component-path-2]: [short reason]
   ...

🔍 Please review the test data file:
   - Verify component mappings are correct
   - Check test case grouping is logical
   - Review test titles, steps, and assertions
   - Review components without test cases and their explanations
   - Add/remove/modify test cases as needed

Once you're satisfied with the test data, you can proceed to generate tests using the test router.
```

---

### Important Notes

1. **File Locations**: Test cases mapping and PR analysis go to `.cursor/skills/frontend/tests/.temp/test-cases-mapping.md` and `component-analysis.md` (see **Generate Test Data from CSV** command for output list).
2. **Base Branch and Changed Files**: **MANDATORY** - Complete Step 2.5 before Step 3.1. Run Step 3.1 with `--base-branch=origin/<branch>` if the user gave a branch name, or omit for default `origin/prestaging`. Only map tests to components in the changed files list.
3. **Change Analysis**: **MANDATORY** - Always analyze what changed in each component (Step 3.2) before mapping tests. Use the change summary to understand what functionality was modified and prioritize components with relevant changes.
4. **Deep Analysis**: **MANDATORY** - Read and understand each component's PURPOSE before mapping. Document what each component DOES, not just what it contains. Cross-reference with changes to identify what was actually modified.
5. **Component Responsibility**: Map tests to the component that OWNS the functionality being tested, not the component that DISPLAYS the result. Prioritize components that have relevant changes.
6. **Test Type Determination**: 
   - If `Acceptance (Yes/No)` = "Yes" → Acceptance test
   - If `Acceptance (Yes/No)` = "No" or empty → Integration test
7. **Component Selection**: 
   - For integration tests: Map to component that OWNS the specific functionality AND has relevant changes
   - For acceptance tests: Map to highest-level component that owns the full workflow AND has relevant changes
   - **Only select components from Step 3.1 `componentPaths` array**
   - **Prioritize components with changes that match the test case's functionality**
8. **Test Grouping**: Group related test cases that test similar functionality to reduce maintenance
9. **Test Title Format**: Use format `[test-id: IDs] Title` from CSV. IDs should not have "TC-"
10. **Assertions**: Ensure full coverage of the "Expected Results" field — every expected result MUST have at least one corresponding assertion. 
   -**Important** Dont just limit to the assertions from the csv file, Ensure very detailed assertions (not just presence/absence checks)
      a. Add assertions to ensure that the complete behaviour is tested. 
      b. If there are any APIs involved in the user actions, ensure the api is called with required payload
      c. If the usecase is related to validation, ensure the presence/absence of the error message
      d. If there are any flashmessages involved, ensure they are verified as well
      e. **Verify actual error message text**, not just presence/absence - use `assert.equal(Page.errorField.errorMessage, 'expected message')` or `assert.ok(Page.errorField.errorMessage.includes('key'))`
      f. **Verify actual data properties** (names, sizes, counts, types) when testing data display - don't just check visibility
---

### After User Review

Once the user confirms the test data is correct:
- The MD file is ready for use by the **Generate Frontend Tests** command
- The test router will read from this file instead of parsing CSV
- User can proceed with test generation workflow
