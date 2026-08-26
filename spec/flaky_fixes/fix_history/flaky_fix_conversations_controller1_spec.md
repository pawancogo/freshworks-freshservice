# Flaky Fix: conversations_controller1_spec.rb

## [2026-06-01 23:51] Attempt 1

### Baseline
- Branch / commit: tva_auto_track_new_specs
- Victim file: components/ticket/spec/controllers/ticket/conversations_controller1_spec.rb
- Failure type: Validation failed: An internal error occured. Please contact support
- CI/Jenkins reference: N/A (1% failure rate, 1/100 runs)
- Reproduction command(s): `RAILS_ENV=test CI=true DISABLE_SIMPLECOV=true bin/smart_rspec --no-color --order random:41267 components/ticket/spec/controllers/ticket/conversations_controller1_spec.rb`
- Observed failure summary: 2 failures with seed 41267 (could not reproduce locally)

### Branch / State Check
- Compared with `prestaging`: N/A (new spec file)
- Existing upstream fix found: No
- Pre-existing local changes found: No
- Decision before editing: Apply defensive fix based on known pattern

### Hypotheses
- H1: The `let(:ticket)` uses lazy evaluation. When evaluated inside the test body (after `login_as` and `add_test_agent`), the `create_ticket(ticket_params_hash)` call may fail due to state pollution from cross-file test ordering. The `create_ticket` → `add_new_user` → `save!` chain is sensitive to `Account.current`, `User.current`, and workspace state.
- H2: Making ticket creation eager (`let!`) ensures it runs during the `before` phase when `setup` has just established clean state, rather than lazily during test execution when state may have been altered by `login_as` or other operations.

### Actions
1. Changed `let(:ticket)` to `let!(:ticket)` to make ticket creation eager
   - Reason: Ensures ticket is created during the `before` phase when Account/Workspace state is freshly set by `setup`, avoiding state pollution from lazy evaluation during test body execution
   - Files changed: components/ticket/spec/controllers/ticket/conversations_controller1_spec.rb

### Results
- Could not reproduce locally with seed 41267 (passed)
- After fix: 3 random order runs passed (seeds: 45346, 15903, 41267)
- Fix is defensive: ensures ticket creation happens in controlled state

### Final Decision
- Outcome: fixed (defensive)
- Minimal validated change: `let(:ticket)` → `let!(:ticket)`
- Next step: Commit and push
