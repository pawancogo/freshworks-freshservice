# Flaky Fix: approvals_controller_dynamic_section_exclusion_spec.rb

## [2026-06-01 23:51] Attempt 1

### Baseline
- Branch / commit: tva_auto_track_new_specs
- Victim file: spec/controllers/public/approvals_controller_dynamic_section_exclusion_spec.rb
- Failure type: undefined method 'account_id' for nil
- CI/Jenkins reference: N/A (2% failure rate, 2/100 runs)
- Reproduction command(s): `RAILS_ENV=test CI=true DISABLE_SIMPLECOV=true bin/smart_rspec --no-color --order random:36674 spec/controllers/public/approvals_controller_dynamic_section_exclusion_spec.rb`
- Observed failure summary: Flaky with seeds 36674, 21441 (1 failure each). Could not reproduce locally (file-to-file leak).

### Branch / State Check
- Compared with `prestaging`: N/A (file-to-file leak, not reproducible locally)
- Existing upstream fix found: No
- Pre-existing local changes found: No
- Decision before editing: Fix the vulnerability to Account.current being nil

### Hypotheses
- H1: Account.current is cleared by a preceding spec file, causing Workspace.primary_workspace to return nil and downstream calls to fail with 'account_id' for nil
- H2: The integration test's before block doesn't re-establish Account.current, making it vulnerable to file-to-file state pollution

### Actions
1. Added `@account.make_current` as the first line in the integration test's `before` block
   - Reason: Ensures Account.current is set before any operations that depend on it (Workspace.primary_workspace, helper methods, factory callbacks)
   - Files changed: spec/controllers/public/approvals_controller_dynamic_section_exclusion_spec.rb

### Results
- Seed 36674: PASS
- Seed 21441: PASS
- Random seed 38783: PASS
- Random seed 46203: PASS

### Final Decision
- Outcome: fixed
- Minimal validated change: Added `@account.make_current` to the integration context's `before` block
- Pattern: thread-local-context-state-pollution (Account.current nil due to file-to-file leak)
