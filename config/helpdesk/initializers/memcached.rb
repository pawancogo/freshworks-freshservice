config = YAML::load_file(File.join(Rails.root, 'config', 'dalli.yml'))[Rails.env].symbolize_keys!

servers = config.delete(:servers)
MEMCACHE_SERVERS = servers

options = { namespace: config[:namespace], compress: true, socket_max_failures: config[:socket_max_failures], down_retry_delay: config[:down_retry_delay], value_max_bytes: config[:max_value_bytes]}
$memcache = ConnectionPool.new(size: 10, timeout: 5) do
  Dalli::Client.new(servers, options)
end

# Standalone (non-pooled) Dalli client for time machine queries, bypassing ConnectionPool
# since these are infrequent, long-lived operations that don't benefit from pooling.
$memcache_timemachine = Dalli::Client.new(servers, options)

# Using :mem_cache_store instead of :dalli_store because it's going to be deprecated - https://github.com/petergoldstein/dalli/commit/f82b9e131fec0b5c3ee341e7c89d7737f67c20a7
# Also, below is used for fragment caching in views where if the memcache endpoint is not available,
# request will fail and page returns 500. MemCacheStore (rails native dalli based active support cache implementation)
# catches the exception and handles it, so page loads fine.

ActionController::Base.cache_store = :mem_cache_store, servers, config

ENV['TIME_BANDITS_VERBOSE'] = 'true' if Rails.env.development?
TimeBandits.add ::TimeBandits::TimeConsumers::GarbageCollection.instance if ENV['TIME_BANDITS_VERBOSE']
TimeBandits.add ::TimeBandits::TimeConsumers::CustomDalli