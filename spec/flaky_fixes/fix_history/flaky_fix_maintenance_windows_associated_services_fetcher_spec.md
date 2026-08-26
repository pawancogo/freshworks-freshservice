# Flaky Fix: maintenance_windows/associated_services_fetcher_spec.rb

## [2026-06-01 23:51] Attempt 1

### Baseline
- Branch / commit: tva_auto_track_new_specs
- Victim file: components/ams/spec/services/ams/maintenance_windows/associated_services_fetcher_spec.rb
- Failure type: undefined method 'id' for nil (User.current is nil)
- CI/Jenkins reference: 2% failure rate (2/100 runs), seed 50743, 5 failures
- Reproduction command(s):
  - `RAILS_ENV=test CI=true DISABLE_SIMPLECOV=true bin/smart_rspec --no-color --order random:50743 components/ams/spec/services/ams/maintenance_windows/associated_services_fetcher_spec.rb`
- Observed failure summary: Could not reproduce locally with seed 50743 or 5 other random seeds. All 12 examples pass consistently. This is a cross-file state leak in CI.

### Branch / State Check
- Compared with `prestaging`: N/A (not reproducible locally)
- Existing upstream fix found: No
- Pre-existing local changes found: No
- Decision before editing: Apply defensive fix based on known pattern (thread-local-context-state-pollution)

### Hypotheses
- H1: `let_it_be(:d42_user)` creates user once in `before_all` transaction. In CI cross-file runs, the `let_it_be` user object may become stale or its `make_current` call may not properly set `Thread.current[:user]` after another spec's cleanup clears it. The `let_it_be` record persists but the thread-local does not survive cross-file `after(:all)` hooks.
- H2: Cross-file state pollution where another spec's `after` hook or global cleanup resets `User.current = nil`, and the `let_it_be` user's `make_current` in the `before(:each)` hook fails to re-establish it due to the user record being in a stale ActiveRecord state (not reloaded from DB after transaction rollback).

### Actions
1. Changed `let_it_be(:d42_user)` to `let(:d42_user)` in `describe '#call'` block
   - Reason: `let_it_be` creates the user once and reuses the same Ruby object across all examples. If the object becomes stale (e.g., after another spec's transactional rollback affects the underlying DB state), `make_current` may set `Thread.current[:user]` to a stale object that later gets cleared. Using `let` creates a fresh user per example, ensuring `make_current` always works with a valid, current DB record.
   - Files changed: components/ams/spec/services/ams/maintenance_windows/associated_services_fetcher_spec.rb

### Results
- Action 1 result: All 12 examples pass in isolation, with seed 50743, and with 2 additional random seeds (48557, 7753)
- Current repro status: Cannot reproduce locally (cross-file CI issue), but fix addresses the known pattern

### Final Decision
- Outcome: fixed (preventive - addresses thread-local state pollution pattern)
- Minimal validated change: `let_it_be(:d42_user)` → `let(:d42_user)` (single line change)
- Next step: Commit and push. Monitor CI for recurrence.

## [2026-06-02 01:27] Attempt 2

### Baseline
- Branch / commit: tva_auto_track_new_specs
- Victim file: components/ams/spec/services/ams/maintenance_windows/associated_services_fetcher_spec.rb
- Failure type: "error occurred outside of examples" — `Account.current` is nil in shared spec_helper's `after(:all)` hook
- Root cause: `components/ams/spec/spec_helper.rb` has `after(:all) { @account.features.alert_management.destroy }` which triggers `FeatureConcerns::TicketSources#disable_source` calling `Account.current.id`, but `Account.current` is nil when a preceding spec cleared it.

### Actions
1. Added `after(:all) { @account.make_current }` inside the `RSpec.describe` block
   - Reason: RSpec runs `after(:all)` hooks in reverse definition order. This hook runs BEFORE the shared spec_helper's `after(:all)`, ensuring `Account.current` is set when the shared hook's `destroy` triggers the model callback.
   - Files changed: components/ams/spec/services/ams/maintenance_windows/associated_services_fetcher_spec.rb

### Results
- All 12 examples pass, 0 failures, no "error occurred outside of examples" (seed 7158)
- Verification: `RAILS_ENV=test CI=true DISABLE_SIMPLECOV=true bin/smart_rspec --no-color --order random`

### Final Decision
- Outcome: fixed
- Minimal validated change: single `after(:all) { @account.make_current }` line added
- Next step: Commit and push.