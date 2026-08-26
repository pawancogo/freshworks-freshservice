# Pre-clean module workflows before example

**Symptom**: Assertions on workflow side effects (e.g. field values after `create` + rule engine) fail intermittently with `--order random`. RSpec may report a numeric mismatch such as `expected: 3` when a token constant (e.g. risk “high”) was not applied because a **different** active workflow ran first or instead.

**Cause**: Examples that build consolidated change (or ticket) workflows assume a clean slate for that `module_id`, but only clean up in `ensure` / `after`. Earlier examples in the same file can leave active workflows on the shared `@account` (especially with `before_all` account scope).

**Correct approach:**

```ruby
it '...' do
  @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['change']).destroy_all
  # then create_consolidated_workflow / trigger subject ...
end
```

**Why**: Matches sibling examples in large controller specs that call `destroy_all` on the relevant `module_id` before setup. Keeps the rule engine’s effective workflow set deterministic for the example without changing application code.

**Related**: `split-before-all-before-each-setup.md` (shared mutable state across examples).
