# Thread-local / Context State Pollution
**Symptom**: `NoMethodError: undefined method 'can_view_all_solutions?' for nil` where the `nil` object is implicitly expected to be `User.current`.

**Before:**
```ruby
before_all do
  @account = Account.first || create(:account)
  @user = @account.users.first || create(:user, account: @account)
  # Missing User.current assignment
end
```

**After:**
```ruby
before_all do
  @account = Account.first || create(:account)
  @user = @account.users.first || create(:user, account: @account)
  User.current = @user
end
```

**Why**: Shared spec environments often set `User.current` implicitly, but in isolated specific tests, you must explicitly set thread-locals. Additionally, if a test explicitly switches workspaces (`workspace.make_current`) and fails before switching back, it leaves the global thread-local state polluted for subsequent tests. Ensure proper resets in `after(:each)` or `ensure` blocks.

---
