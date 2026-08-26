# Write Unit Test

Use the `unit-test-generator` skill to create or update a unit spec for a Ruby file using ITILDesk conventions.

## What to do

1. **Read and follow** the skill at:
   `.cursor/skills/unit-test-generator/SKILL.md`

2. **Identify the target file**:
   - If the user specified a file path (e.g. `lib/memcache_keys.rb`), use that
   - If the user has a file open in the editor, use that file
   - If unclear, ask: "Which file should I write unit tests for?"

3. **Follow the workflow** in the skill to write the unit spec and run verification.

## Output

- New or updated spec file under `unit/` (or component `unit/` path)
- Spec must declare `type: :unit`
