# `flushall` to `flushdb` for Parallel Isolation
> **Status: RESOLVED** — Zero `flushall` calls remain in spec/. Each parallel worker uses a separate Redis DB via `TEST_ENV_NUMBER` in `config/redis.yml`. Kept for prevention.

**Symptom**: `NoMethodError` or `undefined method` errors on cached models (like Workspaces) in parallel execution. One worker clears all Redis databases, wiping out caches for other running workers.

**Before:**
```ruby
before_all do
  $redis_others.flushall
  @source_account = Account.find_by(name: 'Source') || create_new_esm_account('Source', 'test')
end
```

**After:**
```ruby
before_all do
  $redis_others.flushdb
  @source_account = Account.find_by(name: 'Source') || create_new_esm_account('Source', 'test')
end
```

**Why**: `$redis.flushall` clears the entire Redis instance. In a parallel testing environment (`parallel_tests`), workers share the Redis instance but use different databases (DB 0, DB 1, etc.). `flushdb` ensures only the current worker's database is cleared, preserving isolation.

---
