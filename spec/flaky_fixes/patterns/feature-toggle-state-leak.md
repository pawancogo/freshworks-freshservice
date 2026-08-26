# Feature Toggle State Leak
**Contributor**: salai vinoth (2e60391, PR #36249)

**Symptom**: Feature flag enabled in `before_all` leaks to other specs because `before_all` teardown doesn't revert feature state.

**Before:**
```ruby
before(:all) do
  @account.add_feature(:itam_powered_from_device42)
end

after(:all) do
  @account.revoke_feature(:itam_powered_from_device42)
end
```

**After:**
```ruby
before(:each) do
  allow(Account.current).to receive(:itam_powered_from_device42?).and_return(true)
end

# For the disabled context:
before(:each) do
  allow(Account.current).to receive(:itam_powered_from_device42?).and_return(false)
end
```

**Why**: Real `add_feature` modifies the DB. In `before_all`, the feature persists beyond the transaction rollback. Stubs are scoped to each example and automatically reset.

---
