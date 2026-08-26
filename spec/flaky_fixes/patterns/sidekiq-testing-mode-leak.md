# Sidekiq Testing Mode Leak

**Symptom**: `Sidekiq::Testing.inline!` called without a block changes the global testing mode, causing subsequent tests to execute jobs inline unexpectedly.

**Anti-Pattern:**
```ruby
# BAD: Changes global mode
Sidekiq::Testing.inline!
```

**Correct Approach:**
```ruby
# GOOD: Scoped to block
Sidekiq::Testing.inline! do
  # trigger job
end
```

**Why**: `Sidekiq::Testing.inline!` without a block modifies the global state. Using the block form ensures the inline mode is only active for the duration of the block, preventing leaks to other specs.

**RuboCop enforcement**: `SidekiqTestingModeWithoutBlock` cop flags this.