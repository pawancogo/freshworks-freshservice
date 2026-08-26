# Non-Standard Redis Connections (Intra-Worker Per-Example Leak)

**Symptom**: Data written to Redis connections other than `Redis.current` persists across examples within the same parallel worker.

**Context**: `spec_helper.rb:283` only runs `Redis.current.flushdb` per-example. The other connections (`$redis_others` / `BaseRedis`, `$redis_tickets`, `$redis_reports`, `$redis_integrations`, `$redis_portal`) are only flushed at suite end by `ParallelTestsHelper.flush_redis!`. 

**Anti-Pattern:**
```ruby
# BAD: Data leaks to next example in the same worker
before(:each) do
  BaseRedis.set_key("my_key", "value")
end
```

**Correct Approach:**
```ruby
# GOOD: Explicitly flush the specific connection used
after(:each) do
  $redis_others_conn.flushdb
end
```

**Why**: While cross-worker Redis isolation is handled (each worker uses a separate Redis DB number via `TEST_ENV_NUMBER`), intra-worker isolation for non-standard connections is not automatic. You must explicitly flush them in `after(:each)`.