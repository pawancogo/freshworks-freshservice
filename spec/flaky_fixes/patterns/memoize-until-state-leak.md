# `MemoizeUntil` / Cached Lookup State Leak
**Symptom**: A spec that stubs a cached lookup to return `nil` or `false` fails only after another example has already primed the memoized value to `true`. The file may also reproduce with a seed even without a preceding leaker.

**Before:**
```ruby
describe '#force_jwt_auth?' do
  context 'when Redis key is not set' do
    before do
      allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::CHANNEL_API_JWT_ENFORCED).and_return(nil)
    end
  end

  context 'when Redis key is set' do
    before do
      MemoizeUntil.clear_now_for('min', :channel_api_jwt_enforced)
      allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::CHANNEL_API_JWT_ENFORCED).and_return('1')
    end
  end
end
```

**After:**
```ruby
describe '#force_jwt_auth?' do
  before do
    MemoizeUntil.clear_now_for('min', :channel_api_jwt_enforced)
  end

  context 'when Redis key is not set' do
    before do
      allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::CHANNEL_API_JWT_ENFORCED).and_return(nil)
    end
  end
end
```

**Why**: `MemoizeUntil` caches the computed value across examples in the same process. If only one branch clears the memoized key, later examples can read stale state even though they stubbed the underlying Redis call differently. Clear the memoized key at the outer example scope, or stub the memoized method directly when the cache behavior itself is not under test.

---
