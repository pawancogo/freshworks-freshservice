# Extract Test Cases from CSV

Run the **extract-test-cases-from-csv** skill to extract test cases from a CSV sheet and map them to components.

**Note**: The skill `.cursor/skills/frontend/tests/generate-test-data-from-csv` is intended to be used only via this command—not from general chat. See `.cursor/rules/frontend/tests/frontend-test-skills-command-only.mdc`.

## What to do

1. **Read and follow** the skill at:
   `.cursor/skills/frontend/tests/generate-test-data-from-csv/SKILL.md`

2. **If the user has not provided a CSV file**: Ask once:  
   "Please provide the test specification CSV sheet for this PR."  
   Wait for the file path or file.

3. **If the user has not provided the PR base branch**: Ask once:  
   "What is the base branch for your PR? (e.g. prestaging, main). Reply 'default' or 'prestaging' to use origin/prestaging."  
   Wait for the answer before running `--get-changed-files`.

4. Execute the full workflow from the skill (parse CSV → get base branch → get changed files → analyze components → map test cases → write `.cursor/skills/frontend/tests/.temp/test-cases-mapping.md` and `component-analysis.md`).

5. At the end, show the summary and ask the user to review the test data before running the **Generate Frontend Tests** command.

## Output files

- `.cursor/skills/frontend/tests/.temp/test-cases-mapping.md`
- `.cursor/skills/frontend/tests/.temp/component-analysis.md`

## Prerequisite

User must provide (or have already provided) the CSV test specification file path.
