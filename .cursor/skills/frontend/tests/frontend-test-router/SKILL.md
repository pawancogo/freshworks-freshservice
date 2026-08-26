---
name: frontend-test-router
description: Orchestrates the complete frontend test generation workflow; delegates to generate tests, page objects, and Mirage setup. Use ONLY when invoked by the Generate Frontend Tests command.
---

# Frontend Test Router & Orchestrator

This skill owns the complete test generation workflow. When a developer asks to create tests for their changes, follow this flow exactly.

## Invocation policy (command-only)

**Use this skill ONLY when the user has run the Cursor command "Generate Frontend Tests"** (`.cursor/commands/generate-frontend-tests.md`). Do **not** use this skill in response to general chat or ad-hoc requests (e.g. "generate frontend tests", "create tests for my components"). In those cases, tell the user to run the **Generate Frontend Tests** command instead.

## When to Use

Use this skill when:
- The user has run the **Generate Frontend Tests** command and you are executing that command’s instructions
- You are orchestrating the full test-generation flow (mapping file → test files → page objects → Mirage → run tests) as directed by that command

**Prerequisite**: The test cases mapping file must exist (see **Generate Frontend Tests** command or run **Generate Test Data from CSV** first).

## Flow Overview

End-to-end flow and handoffs so the right data is used at each step:

| Phase | What happens | Key input → output |
|-------|----------------|--------------------|
| **Before router** | User runs `extract-test-cases-from-csv` (CSV → mapping + analysis). | CSV file → `.cursor/skills/frontend/tests/.temp/test-cases-mapping.md` + `.cursor/skills/frontend/tests/.temp/component-analysis.md` |
| **Step 0** | Router checks mapping file exists. If not → cancel and tell user to run CSV skill first. | — |
| **Step 1** | Read components + test case counts from mapping file. Present table. **WAIT** for user "yes". | Mapping file → **component list** (locked in for rest of flow) |
| **Step 2** | For each component, determine new vs existing; derive test path, page object, factories, endpoints. Present paths. **WAIT** for user "yes". | Component list → **infrastructure paths** (locked in for 3.0–3.4) |
| **Step 3.0** | Create test-cases-spec at `.cursor/skills/frontend/tests/.temp/test-cases-spec.md` (infra, renderComponent, hooks, each test title/steps/assertions). **WAIT** for user to review and confirm "continue". | Mapping + component-analysis + paths → test-cases-spec.md |
| **Step 3.1** | Invoke `generate_frontend_tests` (implement mode). Same component list; use spec if present. Generate all test files. **WAIT** for "continue". | Spec + mapping + component-analysis → test files (with `[runme]`) |
| **Step 3.2** | Invoke `frontend-page-object-creation`. Same component list + paths. Extract from test files. Generate all page objects. **WAIT** for "continue". | Test files + paths → page objects |
| **Step 3.3** | Invoke `frontend-mirage-setup` (factories only). Same paths. Extract from test files. Generate all factories. **WAIT** for "continue". | Test files + paths → factories |
| **Step 3.4** | Invoke `frontend-mirage-setup` (endpoints only). Same paths. Extract from test files. Generate all endpoints. **WAIT** for "continue". | Test files + paths → endpoints |
| **Step 3.5** | Run lint on all files added/modified in 3.1–3.4. Report lint errors, fix or get user confirmation. **WAIT** for "continue". | Generated paths → no lint errors |
| **Step 4** | Run `npm run test -- --filter='runme'` once. Produce failure report with causes and fixes. **WAIT** for user to confirm before fixing. | — |
| **Step 4.0** | Extract learnings from the error analysis report; append each learning as a single line to `.cursor/skills/frontend/tests/LEARNINGS.md`. | Failure report → LEARNINGS.md |
| **Step 4.1** | Apply fixes (if user confirmed). Remind user to re-run tests and remove `[runme]` when done. | — |

**Single source of truth**: Component list = mapping file (Step 1). Infrastructure paths = Step 2 summary. The spec (Step 3.0) is the reviewable plan; every skill at 3.1–3.4 uses that same list, those same paths, and (for 3.1) the spec; do not recompute or use a different set.

## Instructions

### Skill Structure Overview

This router orchestrates the complete test generation workflow by delegating to specialized skills:

| Skill | Purpose | Invoked At |
|------|---------|------------|
| **This router** | Workflow orchestration, component selection, infrastructure detection | Always (Step 0-3) |
| `extract-test-cases-from-csv` | Excel parsing and test case mapping (separate workflow) | Before this router |
| `generate_frontend_tests` | Test file creation (test-first approach) | Step 3.1 (all components) |
| `frontend-page-object-creation` | Page object extraction/creation | Step 3.2 (all components) |
| `frontend-mirage-setup` | Factory & endpoint extraction/creation | Step 3.3-3.4 (all components) |

**Key Principle**: Test-first approach - write tests first, then extract infrastructure needs from what tests actually use.

**Test execution**: When running tests, use `required_permissions: ['all']` and capture full output (e.g. `2>&1`). The **Generate Frontend Tests** command enforces this.

### MASTER WORKFLOW

### Step 0: Check for Test Cases Mapping File

**CRITICAL**: The test cases mapping file is **MANDATORY**. When run via the **Generate Frontend Tests** command, the command enforces this; otherwise ensure it exists before starting.

1. **CHECK for the mapping file** (path: `.cursor/skills/frontend/tests/.temp/test-cases-mapping.md`):
   ```bash
   test -f .cursor/skills/frontend/tests/.temp/test-cases-mapping.md && echo "File exists" || echo "File not found"
   ```

2. **If mapping file exists**: Read it to extract the list of components with test cases and test case data per component (ID, Title, Steps, Expected Results, Acceptance, etc.). Then proceed to Step 1.

3. **If mapping file does NOT exist**: Cancel the workflow and tell the user to run the **Generate Test Data from CSV** command first (provide CSV and base branch, then return to this workflow once the mapping file is ready).

---

### Step 1: Present All Components and Get Confirmation

**⚠️ STOP AND WAIT**: After asking, DO NOT proceed to Step 2 until the user confirms they want to proceed with all components.

1. **Read components from mapping file**:
   - Extract all component paths from `.cursor/skills/frontend/tests/.temp/test-cases-mapping.md`
   - For each component, count the test cases

2. **PRESENT all components with test case counts**:
   - Display a clear table showing all components and their test case counts
     ```
     📋 COMPONENTS WITH TEST CASES
     
     | Component | Test Cases |
     |-----------|------------|
     | module-tickets/list | 2 |
     | module-tickets/details | 1 |
     
     Would you like to generate test cases for ALL these components? 
     Reply "yes" to proceed with all components, or "no" to cancel.
     ```

3. **WAIT for user confirmation** - Do not proceed until user responds:
   - "yes" or confirmation → proceed to Step 2
   - "no" or cancellation → stop workflow

4. **After receiving confirmation**:
   - Extract all test cases for ALL components from the mapping file
   - **Then proceed to Step 2**

---

### Step 2: Determine Infrastructure Paths for All Components

**⚠️ STOP AND WAIT**: After presenting infrastructure paths, DO NOT proceed to Step 3 until the user confirms.

**For EACH component, determine if it's a new file or existing file update:**

```bash
# Check for existing test files (integration and acceptance)
# Integration test:
find frontend/tests/integration/components -path "*<component-path>/component-test.js" -type f
# Acceptance test:
find frontend/tests/acceptance/components -path "*<component-path>-test.js" -type f
```

**CRITICAL**: Check BOTH integration and acceptance test paths. If EITHER test file exists → PATH B | **If neither exists → PATH A**

---

### PATH A: New File

### A1. Analyze Component to Identify Model Name

**For each component, read the component file to identify:**
1. **Model name**
   a. **Read the component file**: `frontend/app/components/<componentPath>/component.js`
   
   b. **Analyze store operations** to identify model names by searching for these patterns:
      - `store.peekRecord('model-name', ...)`
      - `store.findRecord('model-name', ...)`
      - `store.createRecord('model-name', ...)`
      - `store.query('model-name', ...)`
      - `store.findAll('model-name')`
      - `store.pushPayload({ 'model-name': ... })`
      - `this.store.peekRecord('model-name', ...)` (and other `this.store.*` variations)
      - `@service store` followed by store operations

   c. If model is passed from parent component, analyse the parent component to understand which model is being passed
   
   d. **Extract model names** from steps b and c

   e. ensure the model exists

   f. **Derive infrastructure paths** using the following patterns:
   
   | File Type | Suggested Path |
   |-----------|----------------|
   | Test File | `frontend/tests/integration/components/<componentPath>/component-test.js` |
   | Page Object | `frontend/tests/pages/components/<componentPath>.js` |
   | Mirage Factory | `frontend/mirage/factories/<model-name>.js` |
   | Mirage Endpoints | `frontend/mirage/endpoints/<model-name>.js` |
   
   g. Identify factory and endpoint **for each model name discovered, after ensuring the model exists**
   
   h. **Always suggest page object** (even if component doesn't use models):
      - Path: `frontend/tests/pages/components/<componentPath>.js`
   
   i. **Check file existence** for each suggested path using `fs.existsSync()` or similar and mark accordingly.
   
   j. **Do NOT suggest new fixtures**

---

### PATH B: Existing File Update

### B1. Read Existing Test File First

**CRITICAL**: For each component with existing test file, read it to derive infrastructure:
   - Page object imports
   - Factory usage (server.create, server.createList)
   - Endpoint patterns (server.get/post/put/delete API routes)
   - Fixture imports and loadFixtures calls

---

### Step 2 Summary: Present All Infrastructure Paths

**After analyzing ALL components, present a consolidated list (one component per section):**

```
📋 INFRASTRUCTURE PATHS FOR ALL COMPONENTS

**Component: module-tickets/list** 🆕 New
- Test File: `frontend/tests/integration/components/module-tickets/list/component-test.js` (New)
- Page Object: `frontend/tests/pages/components/module-tickets/list.js` (New)
- Factory: `frontend/mirage/factories/ticket.js` (Existing)
- Endpoints: `frontend/mirage/endpoints/ticket.js` (Existing)

**Component: module-tickets/details** 📝 Existing
- Test File: `frontend/tests/integration/components/module-tickets/details/component-test.js` (Existing)
- Page Object: `frontend/tests/pages/components/module-tickets/details.js` (Existing)
- Factory: `frontend/mirage/factories/ticket.js` (New)
- Endpoints: `frontend/mirage/endpoints/ticket.js` (Existing)

Please review the infrastructure paths above. Reply "yes" to proceed, or suggest modifications.
```

**WAIT for user confirmation** before proceeding to Step 3.

---

### Step 3: Execute Step-by-Step (Batch Generation with Confirmations)

**CRITICAL: Generate ALL files of one type for ALL components, then get confirmation before moving to the next type.**

When invoking each skill below, use the **same component list** you presented in Step 1 (from the mapping file). For Step 3.0–3.4, use the **same infrastructure paths** (test file paths, page object paths, factories, endpoints) you presented and had confirmed in Step 2.

**SPEC-FIRST**: Create a reviewable spec (Step 3.0), wait for user confirmation, then implement tests (Step 3.1). Then derive infrastructure from what the tests actually need.

| # | Step | What | Confirmation Required |
|---|------|------|----------------------|
| 0 | **Test cases spec** | Create `test-cases-spec.md` (infra, hooks, renderComponent, each test title/steps/assertions) | ✅ After spec created — **WAIT for user to review and confirm** |
| 1 | **Test Files** (all components) | `generate_frontend_tests` (implement mode) | ✅ After all test files |
| 2 | **Page Objects** (all components) | `frontend-page-object-creation` | ✅ After all page objects |
| 3 | **Mirage Factories** (all components) | `frontend-mirage-setup` | ✅ After all factories |
| 4 | **Mirage Endpoints** (all components) | `frontend-mirage-setup` | ✅ After all endpoints |
| 5 | **Lint check** (added/modified files) | Run ESLint on paths from 3.1–3.4 | ✅ After lint clean/fixed |

---

### Step 3.0: Create Test Cases Spec and Wait for Confirmation

**Purpose**: Produce a single, reviewable spec so the developer can approve or edit the plan before any test code is written.

**⚠️ STOP AND WAIT**: After creating the spec, DO NOT proceed to Step 3.1 until the user has reviewed the spec and replied "continue".

1. **Invoke `generate_frontend_tests` in spec-only mode** (see that skill’s “Phase 2.5” and “Spec-only vs implement mode”):
   - Inputs: same component list (Step 1), same infrastructure paths (Step 2), mapping file, component-analysis.
   - Output: write **only** the spec file; do **not** generate any test files.

2. **Spec file path**: `.cursor/skills/frontend/tests/.temp/test-cases-spec.md`

3. **Spec content must include**, per component (and globally where relevant):
   - **Infra setup**: which setup calls (e.g. `setupRenderingTest`, `setupMirage`, `setupTranslations`, `setupSinonSandbox`) and why.
   - **`renderComponent`**: function signature, template snippet, and args passed (e.g. `@arg`, `@onAction`).
   - **`hooks.beforeEach`**: every action (e.g. `stubCurrentAccount`, `stubCurrentUser`, `getSinonContext`, `loadFixtures`, `this.server.create` for default data).
   - **`hooks.afterEach`** (if any): cleanup or reset actions.
   - **Per test case**:
     - Test title (including `[runme]` and `[test-id: ...]` for new cases).
     - Steps to perform (numbered, actionable).
     - Assertions (what to assert and expected values/conditions).
     - Data setup for that test (factories, fixtures, stubs, overrides).

4. **After writing the spec**, present to the user:
   ```
   ✅ TEST CASES SPEC CREATED

   📄 Spec file: `.cursor/skills/frontend/tests/.temp/test-cases-spec.md`

   The spec includes infra setup, renderComponent, hooks (beforeEach/afterEach), and each test case with title, steps, assertions, and data setup.

   🔍 Please review the spec and edit the file if needed. When ready, reply:
   - "continue" - proceed to generate test files (Step 3.1)
   - "modify" - describe what to change and I’ll update the spec
   - "skip" - skip test file generation
   ```

5. **WAIT for user confirmation** before proceeding to Step 3.1. Only on "continue" proceed to generate test files.

---

### Step 3.1: Generate All Test Files

**Generate test files for ALL components using the `generate_frontend_tests` skill in implement mode.**

**Note**: Invoke the skill **after** the user has confirmed the spec (Step 3.0). The skill will use the spec at `.cursor/skills/frontend/tests/.temp/test-cases-spec.md` when present to drive implementation. It will generate ALL test files without asking for individual confirmations. After all files are generated, present the summary below and wait for confirmation.

After generating all test files, present:
```
✅ ALL TEST FILES GENERATED

📄 Generated/Updated Files:
- `frontend/tests/integration/components/module-tickets/list/component-test.js`
- `frontend/tests/integration/components/module-tickets/details/component-test.js`

📝 Summary: Created/updated test files for 2 components with X total test cases.

🔍 Please review. Reply:
- "continue" - proceed to generate page objects
- "modify" - tell me which files to change
- "skip" - skip remaining steps
```

**WAIT for user confirmation** before proceeding to Step 3.2.

---

### Step 3.2: Generate All Page Objects

**Generate page objects for ALL components using the `frontend-page-object-creation` skill.**

**Note**: The skill will generate ALL page objects without asking for individual confirmations. After all files are generated, present the summary below and wait for confirmation.

After generating all page objects, present:
```
✅ ALL PAGE OBJECTS GENERATED

📄 Generated/Updated Files:
- `frontend/tests/pages/components/module-tickets/list.js`
- `frontend/tests/pages/components/module-tickets/details.js`

📝 Summary: Created/updated page objects for 2 components.

🔍 Please review. Reply:
- "continue" - proceed to generate Mirage factories
- "modify" - tell me which files to change
- "skip" - skip remaining steps
```

**WAIT for user confirmation** before proceeding to Step 3.3.

---

### Step 3.3: Generate All Mirage Factories

**Generate Mirage factories for ALL components using the `frontend-mirage-setup` skill.**

**Note**: The skill will generate ALL factories without asking for individual confirmations. After all files are generated, present the summary below and wait for confirmation.

After generating all factories, present:
```
✅ ALL MIRAGE FACTORIES GENERATED

📄 Generated/Updated Files:
- `frontend/mirage/factories/ticket.js`
- `frontend/mirage/factories/user.js`

📝 Summary: Created/updated factories for X models.

🔍 Please review. Reply:
- "continue" - proceed to generate Mirage endpoints
- "modify" - tell me which files to change
- "skip" - skip remaining steps
```

**WAIT for user confirmation** before proceeding to Step 3.4.

---

### Step 3.4: Generate All Mirage Endpoints

**Generate Mirage endpoints for ALL components using the `frontend-mirage-setup` skill.**

**Note**: The skill will generate ALL endpoints without asking for individual confirmations. After all files are generated, present the summary below and wait for confirmation.

After generating all endpoints, present:
```
✅ ALL MIRAGE ENDPOINTS GENERATED

📄 Generated/Updated Files:
- `frontend/mirage/endpoints/ticket.js`
- `frontend/mirage/endpoints/user.js`

📝 Summary: Created/updated endpoints for X models.

🔍 Please review. Reply:
- "continue" - proceed to lint check (Step 3.5)
- "modify" - tell me which files to change
- "skip" - skip lint and test execution
```

**WAIT for user confirmation** before proceeding to Step 3.5.

---

### Step 3.5: Lint Check on Added/Modified Files

**Ensure there are no lint errors in the files added or modified in Steps 3.1–3.4 before running tests.**

1. **Collect all file paths** that were generated or updated in this flow:
   - Test files (Step 3.1)
   - Page objects (Step 3.2)
   - Mirage factories (Step 3.3)
   - Mirage endpoints (Step 3.4)

2. **Run ESLint on those paths only** (from repo root):
   ```bash
   cd frontend && npx eslint --cache <path1> <path2> ... 2>&1
   ```
   Use the exact paths you presented in the Step 2 summary (e.g. `tests/integration/components/...`, `tests/pages/components/...`, `mirage/factories/...`, `mirage/endpoints/...`).

3. **Check lint results**:
   - If the run reports no errors or warnings (or only pre-existing ones outside added/modified lines), treat as clean.
   - If there are errors in the added/modified files, list them clearly (file, line, rule, message).

4. **If lint errors exist**: Fix them (e.g. run `eslint --fix` on the same paths where safe, or apply manual fixes), then re-run lint on those paths until clean. Optionally use the editor’s **Read Lints** on the modified paths to confirm.

5. **Present lint summary and WAIT**:
   ```
   ✅ LINT CHECK (Step 3.5)

   📄 Files checked: <list paths>
   🔍 Result: No lint errors. | Lint errors fixed. | Lint report: <brief summary>

   Reply "continue" to proceed to run tests (Step 4), or "modify" to change files.
   ```

**WAIT for user confirmation** before proceeding to Step 4.

---

### Step 4: Run Tests Once and Generate Failure Report

**After all files are generated, run the tests once and provide a comprehensive failure report.**

**Note**: The `[runme]` tag is automatically added to all new test cases during generation (see the `generate_frontend_tests` skill).

**⚠️ STOP AND WAIT**: After generating the report, DO NOT proceed to fix errors until the user confirms they want to proceed with fixes.

1. **Run tests once** (⚠️ **ALWAYS use `required_permissions: ['all']`**):
   ```bash
   cd frontend && nvm use && ./node_modules/ember-cli/bin/ember test --filter='runme' 2>&1
   ```
   - Get full output to capture all failures
   - Capture complete error messages and stack traces
   - Test case run for around 15 mins - hence run with longer timeout

2. **Analyze test results and generate failure report**:
   - Parse test output to identify all failures
   - Never suggest removing a valid assertion as a solution
   - For each failure, extract:
     - **Test name** and test file path
     - **Failure reason** (error message, assertion failure, timeout, etc.)
     - **Root cause analysis** (missing imports, incorrect selectors, API mocks, data setup, etc.)
     - **Suggested resolution** (specific code changes, file updates, etc.)
   - Check browser logs in error output for additional context
   - Group related failures if they share the same root cause

3. **WAIT for user confirmation** before proceeding to Step 4.0.

---

### Step 4.0: Persist Learnings from Error Analysis Report

**After generating the failure report (Step 4), before applying fixes (Step 4.1):**

1. **Read the learnings file** (path: `.cursor/skills/frontend/tests/LEARNINGS.md`). It is autogenerated; the first line is a comment—do not remove it.

2. **Extract learnings from the error analysis report**:
   - From each failure's **root cause** and **suggested resolution**, derive one concise, reusable learning (eg: never updage a fixture value directly).
   - Ensure the added line is generic and not specific to that particular functionality/component
   - One learning per line; each line should be actionable so a future dev (or Cursor) can avoid the same mistake when generating tests.

3. **Append each learning to the learnings file** as a single line (no bullet prefix required; plain lines are fine). Preserve the existing comment line at the top; only append new lines.

4. **Then proceed to Step 4.1** (apply fixes). Step 4.0 runs after the user has already confirmed at Step 4 that they want to proceed with fixes.

---

### Step 4.1: Apply Fixes (Only if User Confirmed)

**Only proceed if user confirmed fixes in Step 4.**

1. **Apply fixes based on user confirmation**:
   - If user said "fix" or "proceed": Apply all suggested fixes
   - If user specified failures: Apply fixes only for those failures
   - If user said "modify": Apply modified fixes as instructed

2. **After applying fixes, inform the user to re-run tests**:
   - Present a summary of fixes applied
   - Instruct user to manually run: `npm run test -- --filter='runme'` and verify whether all cases are passing
   - Also remind the user that all runme tags should be removed once the test cases pass
---

### Global Guardrails

| ✅ MUST DO | ❌ MUST NOT DO |
|------------|----------------|
| **WAIT for user feedback at each step before proceeding** | Proceed automatically without user confirmation |
| **Process ALL components together in each step** | Process components one at a time |
| **Generate all files of one type before moving to next type** | Mix file types in the same generation step |
| Check for existing test file first; follow its patterns | Use `assert.dom()` - use page objects instead |
| DOM interactions go through page objects only | Use `this.sandbox.stub()` - use `getSinonContext()` |
| Use `getSinonContext()` for stubs/spies | Create inline `this.server.get()` - use endpoint files |
| Define one `renderComponent()` per module | Duplicate render calls across tests |
| Declare `assert.expect()` with count | Set computed properties directly |
| Add new cases; preserve existing tests | Modify existing tests unless explicitly requested |
| Create Mirage endpoints/factories in files | Inline Mirage mocks in test files |
| **remove `[runme] tag after fixes** | Leave temporary tags in test files |
| **Always use `required_permissions: ['all']` when running tests** | Run tests without proper permissions |
| **Get complete error logs before filtering** | Use heavy grep filtering that hides errors |
| **Run tests once and generate comprehensive failure report** | Automatically fix errors without user review |
| **Provide failure reasons and suggested resolutions** | Fix errors without explaining root causes |

### CRITICAL WORKFLOW RULES

**The AI MUST follow this interactive pattern:**

1. **Step 0**: Check for mapping file → **Cancel flow** if file doesn't exist (mandatory)
2. **Step 1**: Only after Step 0 complete → Present ALL components with test case counts → **STOP and WAIT** for user confirmation to proceed with all components
3. **Step 2**: Only after Step 1 complete → Determine infrastructure paths for ALL components → **STOP and WAIT** for user confirmation
4. **Step 3**: Only after Step 2 complete:
   - Step 3.0: Create test-cases-spec.md (spec only) → **STOP and WAIT** for user to review and confirm
   - Step 3.1: Generate ALL test files (implement from spec) → **STOP and WAIT** for confirmation
   - Step 3.2: Generate ALL page objects → **STOP and WAIT** for confirmation
   - Step 3.3: Generate ALL Mirage factories → **STOP and WAIT** for confirmation
   - Step 3.4: Generate ALL Mirage endpoints → **STOP and WAIT** for confirmation
   - Step 3.5: Run lint on all added/modified paths → fix any errors → **STOP and WAIT** for confirmation
5. **Step 4**: Only after Step 3.5 complete → run tests once, generate failure report with reasons and suggested fixes → **STOP and WAIT** for user confirmation
6. **Step 4.0**: After Step 4 (before 4.1) → extract learnings from the error analysis report and append each as a single line to `.cursor/skills/frontend/tests/LEARNINGS.md`
7. **Step 4.1**: Only after Step 4 user confirms → apply fixes, re-run tests, generate new report if needed → **STOP and WAIT** for confirmation (repeat until all pass or user stops)

**CRITICAL**: The flow MUST prompt the user at these points:
- After Step 1 (component presentation)
- After Step 2 (infrastructure paths)
- After Step 3.0 (spec created — **WAIT for user to review spec and confirm before implementation**)
- After Step 3.1 (test files generated)
- After Step 3.2 (page objects generated)
- After Step 3.3 (factories generated)
- After Step 3.4 (endpoints generated)
- After Step 3.5 (lint check complete - **WAIT for user to confirm before running tests**)
- After Step 4 (failure report generated - **WAIT for user to review and confirm fixes**; then run Step 4.0 to append learnings, then Step 4.1 to apply fixes)
- After Step 4.1 (fixes applied and tests re-run - repeat if needed)

**DO NOT**:
- Skip ahead to later steps without user confirmation
- Generate files of different types in the same step
- Proceed automatically after asking a question
- Proceed without the mandatory mapping file
- Process components one at a time
- Automatically fix test errors without generating a failure report first
- Fix errors without providing failure reasons and suggested resolutions
