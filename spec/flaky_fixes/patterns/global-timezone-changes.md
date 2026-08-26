# Global Timezone Changes

**Symptom**: `Time.zone=` changes the global timezone, causing subsequent specs that rely on the default timezone to fail.

**Anti-Pattern:**
```ruby
# BAD: Changes timezone globally
before do
  Time.zone = 'Pacific Time (US & Canada)'
end
```

**Correct Approach:**
```ruby
# GOOD: Use Time.use_zone block
around do |example|
  Time.use_zone('Pacific Time (US & Canada)') { example.run }
end
```

**Why**: `Time.zone=` mutates global state. `Time.use_zone` safely scopes the timezone change to the block and restores the previous timezone afterward.

**RuboCop enforcement**: `GlobalTimezoneChange` cop flags this.