# WebMock Enable/Disable Leak

**Symptom**: Manual `WebMock.enable!` or `WebMock.disable!` calls conflict with the global WebMock configuration, causing subsequent tests to either fail to make real requests or fail to mock them.

**Anti-Pattern:**
```ruby
# BAD: Manual toggling leaks state
before do
  WebMock.disable!
end
```

**Correct Approach:**
```ruby
# GOOD: Remove manual calls
# WebMock is configured globally via `spec/support/webmock_helper.rb`.
# If you need to allow real connections for a specific test, use:
before do
  WebMock.allow_net_connect!
end

after do
  WebMock.disable_net_connect!
end
```

**Why**: Manual enable/disable calls bypass the global setup and teardown logic, leading to unpredictable state for other tests.

**RuboCop enforcement**: `PreventWebmockEnableDisable` cop flags manual calls.