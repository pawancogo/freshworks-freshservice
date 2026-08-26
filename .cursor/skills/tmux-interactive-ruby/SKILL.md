# Tmux Interactive Ruby Session (rdbg, rails c, irb)

Use this skill when you need to interactively explore Ruby/Rails code, debug tests, or query the database in a safe, isolated, and parallel-friendly way.

This skill leverages `tmux` to run interactive REPLs (`rdbg`, `rails console`, `irb`) in the background. It allows agents to programmatically send commands and read outputs without blocking or hanging.

## Core Mechanics & Setup

### 0. Prerequisite Check
Before starting, verify that `tmux` is installed by running `tmux -V`. If it is not installed or returns an error, **STOP** and ask the user to install it (e.g., `brew install tmux` on macOS or `sudo apt install tmux` on Linux) before proceeding.

### 1. Universal REPL Support
You can run any interactive Ruby session inside a detached tmux session. Always assign a `<unique_id>` (e.g., `debug_spec_123`) to avoid collisions between parallel agents.

- **Debugger (`rdbg`)**:
  Use non-invasive breakpoints via the command line to avoid modifying source files.
  `rdbg -e 'b <file>:<line>' -e 'c' -- bundle exec rspec <file>`
  *(Note: If the test runner is a bash wrapper script instead of a ruby executable, you MUST add the `-c` flag so `rdbg` traces child processes: `rdbg -c -e ...`)*
- **Rails Console**:
  `bin/rails console` (or `RAILS_ENV=test bin/rails c` if testing database state)
- **IRB**:
  `irb`

### 2. The Universal Tmux Command (with Auto-Cleanup TTL)
To prevent dangling processes and DB lock exhaustion if an agent crashes, you MUST use `tmux`'s `monitor-silence` feature as a dead-man's switch. It will automatically kill the session after 5 minutes (300 seconds) of inactivity.

**Always use this exact pattern to start the session:**
```bash
tmux kill-session -t <unique_id> 2>/dev/null || true
tmux new-session -d -s <unique_id> "<REPL_COMMAND>" \; set-option -t <unique_id> monitor-silence 300 \; set-option -t <unique_id> silence-action any \; set-hook -t <unique_id> alert-silence 'kill-session -t <unique_id>'
```
*(Replace `<unique_id>` with your session name, and `<REPL_COMMAND>` with the rdbg/rails/irb command).*

### 3. Interaction (Sending Commands)
Wait a few seconds for the REPL to boot, then send commands using `send-keys`. Always target pane `0.0`.
```bash
tmux send-keys -t <unique_id>:0.0 "your_ruby_command_here" C-m
```
*(Note: `C-m` simulates pressing the Enter key).*

### 4. Observation (Reading Output)
Wait 1-2 seconds for the command to execute, then capture the pane's scrollback history.
```bash
tmux capture-pane -p -S -8000 -t <unique_id>:0.0
```

### 5. Clean Teardown
When you are completely finished, explicitly kill the session. **Always capture your final output BEFORE sending a `q` or `c` that might exit the REPL**, as the tmux session will close immediately when the REPL exits.
```bash
tmux kill-session -t <unique_id>
```

---

## Strict Safety Rules

1. **READ-ONLY ONLY**: You must NEVER execute CRUD operations (`create`, `update`, `delete`, `save!`, `destroy_all`) inside the debugger or rails console. This tool is strictly for observation (`info`, `p variable`, `User.count`, `Account.current.mode`, etc.). Modifying the database via the console can permanently pollute the test state or development database.
2. **No Source File Modifications for Breakpoints**: Never add `binding.break` or `binding.pry` to the codebase files. Always use the `rdbg -e 'b <file>:<line>'` CLI arguments.
3. **Wait for Boot**: Rails console and test runners take time to boot. Always add a `sleep` (e.g., 10-20 seconds for rails console, 5-10 seconds for rspec) before sending your first command or capturing the pane.

## Example Workflow (Debugging a Test)

```bash
# 1. Start the debugger with a non-invasive breakpoint at line 123
tmux kill-session -t debug_test_123 2>/dev/null || true
tmux new-session -d -s debug_test_123 "rdbg -e 'b spec/models/user_spec.rb:123' -e 'c' -- bundle exec rspec spec/models/user_spec.rb:123" \; set-option -t debug_test_123 monitor-silence 300 \; set-option -t debug_test_123 silence-action any \; set-hook -t debug_test_123 alert-silence 'kill-session -t debug_test_123'

# 2. Wait for RSpec to boot and hit the breakpoint (adjust sleep based on app size)
sleep 15

# 3. Check the state
tmux send-keys -t debug_test_123:0.0 "p User.count" C-m
sleep 2
tmux capture-pane -p -S -8000 -t debug_test_123:0.0

# 4. Continue execution
tmux send-keys -t debug_test_123:0.0 "c" C-m

# 5. Clean up
tmux kill-session -t debug_test_123
```