# Instance Variable Memoization / Object-Level Caching Leaks

**Symptom**: Tests that rely on cached/memoized data (e.g., `Account.current.subscription_from_cache`) fail because they read stale data set by a previous test modifying the same reused object.

**Context**: Actual Memcache is stubbed out in the test environment (via `FakeDalli`). The "cache leaks" are actually caused by instance variable memoizations (e.g., `@subscription_from_cache ||= ...`) on Ruby objects like `Account` or `Workspace`. Because these objects are often reused across examples (via `let_it_be` or `before_all`), their memoized state persists and leaks into subsequent tests.

**Correct Approach:**
```ruby
# Preferred: Mock the cache read method instead of mutating the real object
allow(@account).to receive(:subscription_from_cache).and_return(my_mocked_subscription)

# Alternative: If you must mutate the real object, explicitly clear the memoized variable
after(:each) do
  @account.clear_subscription_from_cache
  # or @account.clear_ticket_fields_from_cache, etc.
end
```

**Why**: Reusing objects across tests via `let_it_be` or `before_all` means their instance variables persist. If a method memoizes a value, that value will not be re-evaluated in the next test unless explicitly cleared or mocked.