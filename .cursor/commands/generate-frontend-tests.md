# Generate Frontend Tests

Run the **generate-frontend-tests** workflow to generate frontend tests from the test cases mapping (page objects, Mirage, test files, then run tests).

**Note**: Skills under `.cursor/skills/frontend/tests` (including the router and sub-skills) are intended to be used only via this command and the "Extract Test Cases from CSV" command—not from general chat. See `.cursor/rules/frontend/tests/frontend-test-skills-command-only.mdc`.

## Prerequisite

The test cases mapping must already exist. If not, run the **Generate Test Data from CSV** command first.

- Required file: `.cursor/skills/frontend/tests/.temp/test-cases-mapping.md`
- Optional: `.cursor/skills/frontend/tests/.temp/component-analysis.md`

## What to do

1. **Read and follow** the skill at:
   `.cursor/skills/frontend/tests/frontend-test-router/SKILL.md`

2. **Step 0**: Check that `.cursor/skills/frontend/tests/.temp/test-cases-mapping.md` exists. If it does not, stop and tell the user to run the "Generate Test Data from CSV" command first and provide the CSV + base branch.

3. Execute the full router workflow:
   - Step 1: Read mapping file, present component list, **wait for user "yes"**
   - Step 2: Derive test paths, page objects, factories, endpoints; present paths, **wait for user "yes"**
   - Step 3.1: Invoke `generate_frontend_tests` for all components, **wait for "continue"**
   - Step 3.2: Invoke `frontend-page-object-creation`, **wait for "continue"**
   - Step 3.3: Invoke `frontend-mirage-setup` (factories), **wait for "continue"**
   - Step 3.4: Invoke `frontend-mirage-setup` (endpoints), **wait for "continue"**
   - Step 3.5: Run lint on all files added/modified in 3.1–3.4; fix any errors; **wait for "continue"**
   - Step 4: Run `npm run test -- --filter='runme'` with `required_permissions: ['all']`, produce failure report, **wait for user to confirm before fixing**
   - Step 4.1: Apply fixes if user confirmed; remind to re-run tests and remove `[runme]`

4. Use the **same component list and paths** from Step 1 and Step 2 for all of 3.1–3.5; do not recompute.

5. When running tests, always use `required_permissions: ['all']` and capture full output (e.g. `2>&1`).
