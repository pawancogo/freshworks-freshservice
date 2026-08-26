# Autoresearch RSpec Fix Workflow

Use this skill when the user asks to "fix flaky test in [file]", "run autoresearch fix on [file]", "debug order dependent spec [file]", or when asked to run it on multiple files or a directory (e.g., "run autoresearch fix on [multiple files] or [directory]").

This skill codifies a strict, iterative, and log-based debugging workflow for fixing flaky RSpec tests without introducing new CI failures or wasting context window space.

## 1. Setup Tracking
**MANDATORY FIRST STEP**: Subagents MUST NOT skip this under any circumstances.
Always create or update a tracking file at `spec/flaky_fixes/fix_history/flaky_fix_<filename_without_ext>.md`.

- **If the file already exists**: You MUST read it first to understand past attempts. When updating, you MUST preserve all existing content. Either use a shell command to append (`cat >> ...`) or read the full content and use the Write tool with the old content + your new section appended at the bottom. NEVER overwrite or truncate the history.
- **If the file does not exist**: Create it and start your tracking.

Use this append-only structure for every new attempt:

```markdown
## [YYYY-MM-DD HH:MM] Attempt N

### Baseline
- Branch / commit:
- Victim file:
- Failure type:
- CI/Jenkins reference:
- Reproduction command(s):
- Observed failure summary:

### Branch / State Check
- Compared with `prestaging`:
- Existing upstream fix found:
- Pre-existing local changes found:
- Decision before editing:

### Hypotheses
- H1:
- H2:

### Actions
1. [command or code change]
   - Reason:
   - Files changed:
2. [command or code change]
   - Reason:
   - Files changed:

### Results
- Action 1 result:
- Action 2 result:
- Current repro status:

### Final Decision
- Outcome: fixed / not fixed / blocked / needs upstream sync
- Minimal validated change:
- Next step:
```

Tracking requirements:
- Keep the file append-only. Never delete or rewrite prior attempts.
- Record every spec change you made under `### Actions`, including the exact file touched and a short reason.
- Record every verification command you ran and whether it passed, failed, or was inconclusive.
- If you reverted a failed attempt, explicitly log that revert as an action and explain why.
- If you discover the likely fix already exists on `prestaging`, or the branch needs rebase/merge, record that in `### Branch / State Check` and stop adding new code changes.
- Keep failure summaries short and factual; avoid pasting huge raw logs when a 1-3 line summary is enough.

Note: The `flaky_fix_*.md` markdown file must be tracked, committed, and pushed as it serves as a historical record for validation.

## 2. Baseline Execution & Discovery (Log-Managed)
**CRITICAL**: Always use `bin/smart_rspec` for running tests. This wrapper fixes internal DB lock timeouts when running parallel agents.
**IMPORTANT**: Some agents run `rspec` directly rather than waiting for `smart_rspec` to pick it up, which will cause DB locks for other parallel subagents. You **MUST wait for `smart_rspec` to acquire a slot** and **STRICTLY No other attempts to run rspec**. The maximum wait time will be 30 minutes. If there is no response even after 30 minutes, stop the work and update the user or the main chat to look at the issue.

Failures are generally either **"within file dependency"** or **"file to file leak"**.
Running `within-file-check` is computationally costly. Instead, rely on simple `isolation` vs `random` local runs to determine the failure type.

To prevent massive terminal outputs from bloating your context window and confusing parsers with ANSI color codes, **always use `--no-color`, pipe output to `/tmp`, and parse it with shell tools**:

```bash
# 1. Run in isolation
RAILS_ENV=test CI=true DISABLE_SIMPLECOV=true bin/smart_rspec --no-color <file> | tee /tmp/<filename>_isolation.log
tail -n 20 /tmp/<filename>_isolation.log

# 2. Run in random order
RAILS_ENV=test CI=true DISABLE_SIMPLECOV=true bin/smart_rspec --no-color --order random <file> | tee /tmp/<filename>_random.log
grep -A 5 "Failures:" /tmp/<filename>_random.log
```

**If Tests Pass Locally (Cannot Reproduce):**
If the test passes in both isolation and random order during baseline execution, **NEVER attempt to blindly fix it**. Instead:
1. Stop execution.
2. Document "Could not reproduce locally" in the tracking file along with a timestamp.
3. Ask the user for a specific failing RSpec seed (e.g., `--seed 12345`) or the CI failure logs to proceed.

## 3. Pattern Lookup & Catalog Update

Before starting targeted debugging, consult the `spec/flaky_fixes/patterns/` directory to see if the failure matches a known pattern.
- If the fix represents a novel root cause that is **generic across the project no file specific pattern should be added**, create a new pattern file in `spec/flaky_fixes/patterns/` before committing.
- **Anti-Patterns Rule**: If a user reports that a specific pattern causes a lot of breaking or issues, ask the user for confirmation to move it to an anti-pattern. If confirmed, rename and update the pattern file to be an anti-pattern (`anti-pattern-<name>.md`).

## 4. Targeted Debugging Phase

### Discovery
If you need to confirm if a file is order-dependent before debugging, use the discovery tool:
`RAILS_ENV=test CI=true DISABLE_SIMPLECOV=true bin/within-file-check <file>`
*(Note: Do not attempt to attach `rdbg` to `within-file-check`)*

### Order Dependency Isolation
If the failure is due to dependent order, use the RSpec bisect command to find the minimal failing combination:
`RAILS_ENV=test CI=true DISABLE_SIMPLECOV=true bin/smart_rspec --bisect <file>`

### Deep State Inspection (Interactive Debugging)
**IMPORTANT**: The MCP debugger is powerful but slow due to Rails boot times. **Always try standard log-based debugging and code reading first.** Only use the MCP debugger as a fallback when you specifically need to inspect deep runtime state or evaluate complex variables that aren't obvious from reading the code.

If you must inspect state, use the generic interactive debugging tool to inspect the shared state (e.g., `Account.current`, DB record counts, Redis keys, Thread locals) or local variables to determine the root cause.

**Primary Method: `rails-debug-mcp` (Preferred)**
Check if the `user-rails-debug` MCP server is available in your configured tools. This is the preferred method because it provides structured data, avoids flaky screen scraping, and safely handles parallel test execution.

**The Golden Payload for Debugging RSpec:**
When calling the `debug_rspec` tool, you MUST use this exact configuration pattern to avoid timeouts:
```json
{
  "server": "user-rails-debug",
  "toolName": "debug_rspec",
  "arguments": {
    "spec_path": "spec/path/to/file_spec.rb",
    "break_line": 123,
    "command": "bin/smart_rspec spec/path/to/file_spec.rb:123",
    "use_ephemeral_hook": true
  }
}
```

**Critical Rules for the Payload:**
1. `command`: MUST use `bin/smart_rspec` (for DB lock isolation) and MUST append the line number (e.g., `:123`) to tell RSpec which specific test block to run. This prevents running the entire file.
2. `use_ephemeral_hook`: MUST be `true`. This boots Rails at native speed and prevents the MCP from timing out during the massive boot process.
3. `break_line`: This tells the debugger exactly where to pause execution. It MUST be an exact, executable line of Ruby code (not a blank line). **Tip:** Set this to a line *after* complex execution blocks (like `Sidekiq::Testing.inline! do`) to avoid `ThreadError: can't be called from trap context` when evaluating code.

**Workflow:**
1. Call `debug_rspec` with the Golden Payload.
2. Use `evaluate_code` (passing the returned `session_id`) to inspect state.
3. Use `next`, `step`, or `continue_execution` to control flow.
4. **MANDATORY**: Always call `disconnect(session_id: "...")` when finished to release the database lock. *(Note: The MCP server is configured with a 5-minute inactivity timeout as a fallback, but you should always disconnect explicitly).*

**Fallback Method: Tmux Interactive Ruby**
If the `user-rails-debug` MCP is not configured or fails, fallback to the **Tmux Interactive Ruby** skill (`.cursor/skills/tmux-interactive-ruby/SKILL.md`).

Example:
```bash
tmux kill-session -t debug_spec 2>/dev/null || true
tmux new-session -d -s debug_spec "RAILS_ENV=test CI=true DISABLE_SIMPLECOV=true rdbg -c -e 'b <file>:<line>' -e 'c' -- bin/smart_rspec --order random:12345 <file>" \; set-option -t debug_spec monitor-silence 300 \; set-option -t debug_spec silence-action any \; set-hook -t debug_spec alert-silence 'kill-session -t debug_spec'
```

## 5. Strict Fixing Rules

You MUST adhere to the following rules when applying fixes:

1. **Restrict File Modifications & Prevent Scope Creep**: You must ONLY modify files ending in `_spec.rb` (for tests) and `.md` (for tracking files and pattern catalog). Application code (`app/`, `lib/`, etc.) and helper files MUST NOT be touched. You MUST NOT modify any shared example files (files in `shared_examples` directories or containing `shared_examples`). Do NOT reformat surrounding code, align variables, or attempt to fix unrelated linting/Rubocop offenses. Only change the exact lines necessary to fix the flakiness.
2. **NEVER Delete Tests**: NEVER delete an `it` block. If it cannot be fixed:
   - Update the user.
   - Recommend marking it as `xit`.
   - Check git history (`git log -S "it x27...x27" <file>`) to find the person who created it and the person who last touched the file, and share those two names with the user.
3. **Setup/Teardown & Assertion Refinement**: Prefer fixing state leaks in setup/teardown blocks (`before_all`, `before(:each)`, `after(:all)`, `after(:each)`). However, if a test relies on brittle or order-dependent assertions (e.g., using `.first` without ordering, or asserting against hardcoded array indexes like `parsed_response[x27agentsx27][0]`), you MAY update the test body to make the assertion deterministic (e.g., finding the object by its ID). **STRICTLY Do not** completely rewrite the core business logic the test is meant to verify and Striclty dont change the assertions.
4. **No Database/Formserv Operations**: Do NOT run any `db:bootstrap`, `db:*`, or formserv setup operations from the terminal. If you suspect the db or formserv has gotten corrupt or has a local setup issue, update the user to fix it. NEVER try to set them up on your own. Keep in mind that transaction rollback is enabled in tests.
5. **Avoid Helper Modifications**: If a broader/wider helper change is involved, you **MUST NOT** commit. You must STRICTLY update the user on next steps.
6. **Minimal Change Refinement & Anti-Looping**: After finding an initial fix, perform up to 3 additional iterations aimed at minimizing the change. You MUST read the `flaky_fix_*.md` file before proposing a fix and NEVER propose or apply a code change that has already been attempted and recorded as a failure. Require updating the findings in the `flaky_fix_*.md` document once the minimal change is validated.
7. **Clean Slate for New Attempts (No Stacking Fixes / Check Upstream First)**: If an attempted fix fails to resolve the flakiness, do NOT stack a second fix on top of the failed one. First return the spec to the pre-attempt baseline while preserving unrelated user changes. Before trying a new implementation, check these scenarios:
   - **Fix already exists on `prestaging` or target base branch**: If the same spec, its setup, or an adjacent support file already has a plausible flaky-test fix on `prestaging`, STOP and ask the developer to rebase or merge with `prestaging` first instead of re-implementing the fix locally.
   - **Local branch is behind and repro may be stale**: If the failure may be explained by drift from `prestaging` (for example, the repro disappears or behavior changes after comparing with upstream), document that and ask the developer to sync the branch before more debugging.
   - **Pre-existing unmerged local changes**: If the spec or nearby support code already contains someone else's unmerged fix attempt, do NOT layer more changes on top of it. Ask the user whether to keep it, drop it, or sync with `prestaging` first.
   - **Failed attempt was your own**: Remove only your failed changes, then retry from a clean baseline.
   - **Environment/setup drift**: If evidence points to stale local state, stale caches, missing branch sync, or another non-code issue rather than a code defect, STOP and report that to the user instead of adding more code.
   Document which branch/state check you performed in the tracking file before starting the next attempt.
8. **Never Use Anti-Patterns**: You must NEVER use an anti-pattern to fix a test. If a proposed fix matches an anti-pattern in `spec/flaky_fixes/patterns/`, you must find an alternative approach or update the user.
9. **Fix `unstub_s3: true` Tests**: Historically when they introducted mocks for s3 they already had legacy specs and they added unstub_s3: true to let they as they are without breaking. You can try to fix this without breaking the assertion if possible, else you can leave them as it is.
10. **Timeboxing & Escalation**: Timebox your debugging effort to a maximum of **1 hour** (unless specified otherwise by the user). If you cannot fix the issue within this timeframe, **STOP**. Document your findings, what you have tried, and your current hypotheses in the tracking document, then report back to the user for guidance. Do not get stuck in an infinite loop.

## 6. Verification & Commit

1. **Focused Execution**: If a specific line was failing, run `RAILS_ENV=test CI=true DISABLE_SIMPLECOV=true bin/smart_rspec --no-color <file>:<line>` first to verify the fix locally.
2. **Full Verification**: Run `RAILS_ENV=test CI=true DISABLE_SIMPLECOV=true bin/smart_rspec --no-color --order random <file>` at least twice to confirm the flakiness is entirely resolved.
3. **Commit**: Automatically commit the fix and the tracking file, then push:
   ```bash
   git add <file> spec/flaky_fixes/fix_history/flaky_fix_<filename_without_ext>.md
   # Also add any new pattern files if created: git add spec/flaky_fixes/patterns/...
   git commit -m "Fix flaky test in <file>" --no-verify
   git push
   ```

## 7. Multi-Agent Batch Orchestration

When requested to fix multiple files in bulk, use the following slot-based orchestration workflow:

1. **Queue & Todo Initialization**:
   - The Root Agent creates a `TodoWrite` list for all requested files.
   - Determine concurrency $N$ (default 10, or user-specified) and a watchdog timeout $T$ per subagent (default 1 hour, or user-specified).

2. **Parallel Dispatch**:
   - The Root Agent dispatches up to $N$ parallel `Task` subagents, each assigned to fix one specific file. Subagents must be completely isolated (relying on `bin/smart_rspec` for DB locks) to safely support this concurrency model.
   - Track which file is assigned to each active subagent.

3. **Continuous Collection And Slot Refill**:
   - Do NOT wait for an entire batch to finish before collecting results.
   - Poll active subagents periodically.
   - As soon as any subagent completes, immediately collect its result, mark its Todo as `completed` or `cancelled` as appropriate, and launch the next queued file into the newly freed slot.
   - Keep the worker pool full whenever queued files remain.

4. **Watchdog Timeout (Not A Batch Gate)**:
   - The timeout exists only to detect stuck or overlong subagents. It MUST NOT block completed work from being collected.
   - If a subagent exceeds $T$, collect its current state or "handoff content" (e.g., what was tried, current hypotheses, last output, and any relevant temp files or repro commands) before stopping it.
   - Mark that file as `cancelled` for the current attempt and immediately re-queue it behind currently pending work unless the user asked to stop.

5. **Re-queueing And Resume Handoff**:
   - When re-triggering a previously stopped file, the Root Agent MUST pass the collected handoff content to the new subagent so it can resume exactly where the previous one left off without losing progress.
   - Prefer re-queued files when filling newly freed slots, unless the user asked for a different priority.

6. **Termination Condition**:
   - Continue this refill loop until all files are successfully fixed, explicitly marked unfixable, or the user asks to stop.