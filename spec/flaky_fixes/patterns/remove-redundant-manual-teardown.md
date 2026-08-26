# Remove Redundant Manual Teardown
**Contributor**: anupama (42fcebb PR #37191, 83d5953 PR #37537, 6d666eb PR #37657)

**Symptom**: `after(:all)` blocks that manually destroy records are unnecessary and can mask real issues.

**Before:**
```ruby
after(:all) do
  @test_workspace.destroy
  @account.config_items.where(ci_type_id: @hardware.id).destroy_all
end

after(:each) do
  @items.each { |item| item.destroy }
  Config.send(:get_from_cache, :device42_discovery).destroy!
end
```

**After:**
```ruby
# Removed - transactional fixtures handle cleanup automatically
```

**Why**: With `use_transactional_fixtures = true` (the default), all DB changes within an example are rolled back automatically. Manual `destroy` calls in `after` hooks are redundant, add execution time, and can cause errors if the record was already rolled back.

**For known-flaky examples** not yet diagnosed, use `xit` to skip them rather than deleting:
```ruby
xit 'does something flaky' do
  # TODO: investigate order dependency
end
```

---
