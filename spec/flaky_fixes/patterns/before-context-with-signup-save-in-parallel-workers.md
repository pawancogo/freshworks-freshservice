# `before(:context)` with `Signup.save` in parallel workers
**Symptom**: `Workspace.primary_workspace` or `Account.current.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)` returns `nil` in specs.

**Before:**
```ruby
before_all do
  @source_workspace = @source_account.workspaces.primary_workspace
  @source_workspace.make_current
end
```

**After:**
```ruby
before_all do
  @source_workspace = @source_account.workspaces.primary_workspace || @source_account.workspaces.first
  @source_workspace&.make_current
end
```

**Why**: In the test environment, Sidekiq runs in `fake!` mode (jobs captured, not executed). The actual cause of nil `primary_workspace` is that seed fixture specs use `before(:context)` with `Signup.new(...).save`, which runs outside the transactional fixture scope. When parallel workers execute `Signup.save` simultaneously, MySQL role-grant operations conflict (e.g., "not authorized to grant role Account Admin"), causing the account/workspace creation to fail silently. Falling back to `.first` is a defensive fix, but the root fix is migrating `before(:context)` to `before_all` (TestProf) and checking `Signup.save` return values.

---
