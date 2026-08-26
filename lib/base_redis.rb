class BaseRedis
  @connection = $redis_others

  class << self
    attr_reader :connection

    def key_exists?(key)
      newrelic_begin_rescue { connection.exists(key) }
    end

    def set_key(key, value)
      newrelic_begin_rescue { connection.set(key, value) }
    end

    def set_expiry(key, time_in_seconds)
      newrelic_begin_rescue { connection.expire(key, time_in_seconds) }
    end

    def get_expiry(key)
      newrelic_begin_rescue { connection.ttl(key) }
    end

    def get_key(key)
      newrelic_begin_rescue { connection.get(key) }
    end

    def remove_key(key)
      newrelic_begin_rescue { connection.del(key) }
    end
    alias :del :remove_key

    def incr_key(key)
      newrelic_begin_rescue { connection.incr(key) }
    end

    def decr_key(key)
      newrelic_begin_rescue { connection.decr(key) }
    end

    def save_full_hash_in_key(key, hash)
      newrelic_begin_rescue { connection.mapped_hmset(key, hash) }
    end

    def bulk_add_fields_to_hash(key, fields_and_values)
      newrelic_begin_rescue { connection.hmset(key, *fields_and_values.flatten) }
    end

    def get_full_hash(key)
      newrelic_begin_rescue { connection.hgetall(key) }
    end

    def add_to_hash(hash, key, value)
      newrelic_begin_rescue { connection.hset(hash, key, value) }
    end

    def incr_value_of_hash_key(hash, key, value = 1)
      newrelic_begin_rescue { connection.hincrby(hash, key, value.to_i) }
    end

    def get_value_from_hash_key(hash, key)
      newrelic_begin_rescue { connection.hget(hash, key) }
    end

    def hdel(hash, key)
      newrelic_begin_rescue { connection.hdel(hash, key) }
    end

    def hlen(hash)
      newrelic_begin_rescue { connection.hlen(hash) }
    end

    def hexists(hash, key)
      newrelic_begin_rescue { connection.hexists(hash, key) }
    end

    def set_key_with_expiry(key, time_in_seconds, value, only_if_absent = false)
      newrelic_begin_rescue do
        options = { ex: time_in_seconds }
        options[:nx] = true if only_if_absent
        connection.set(key, value, **options)
      end
    end

    def sismember?(key, value)
      newrelic_begin_rescue { connection.sismember(key, value) }
    end

    def smembers(key)
      newrelic_begin_rescue { connection.smembers(key) }
    end

    def srem(key, value)
      newrelic_begin_rescue { connection.srem(key, value) }
    end

    def scard(key)
      newrelic_begin_rescue { connection.scard(key) }
    end

    def sadd(key, values, ttl = 0)
      newrelic_begin_rescue do
        connection.sadd(key, values)
        connection.expire(key, ttl) if ttl > 0
      end
    end

    def set_key_and_expiry(key, value, expires = 86400)
      newrelic_begin_rescue do
        connection.set(key, value)
        connection.expire(key, expires)
      end
    end

    def set_key_and_expiry_milliseconds(key, value, expires_in_ms = 86400000)
      newrelic_begin_rescue do
        connection.set(key, value)
        connection.pexpire(key, expires_in_ms)
      end
    end

    def set_others_sorted_key(key, value, member)
      newrelic_begin_rescue { connection.zadd(key, value, member) }
    end

    def sorted_key_exists(key, member)
      newrelic_begin_rescue do
        $redis_others.zscore(key, member).present?
      end
    end

    def remove_others_sorted_key(key, member)
      newrelic_begin_rescue do
        $redis_others.zrem(key, member)
      end
    end

    def delete_member_sorted_set_redis(key, member)
      newrelic_begin_rescue { connection.zrem(key, member) }
    end

    def zrangebyscore(key, start, stop)
      newrelic_begin_rescue { connection.zrangebyscore(key, start, stop) }
    end

    def zrange(key, start, stop)
      newrelic_begin_rescue { connection.zrange(key, start, stop) }
    end

    def zscore(key, member)
      newrelic_begin_rescue { connection.zscore(key, member) }
    end

    def rpush(key, value)
      newrelic_begin_rescue { connection.rpush(key, value) }
    end

    def lrange(key, from = 0, to = -1)
      newrelic_begin_rescue { connection.lrange(key, from, to) }
    end

    def incrby(key, value)
      newrelic_begin_rescue { connection.incrby(key, value) }
    end

    def incr_key_with_expiry(key, expires = 86400)
      newrelic_begin_rescue do
        connection.incr(key)
        connection.expire(key, expires)
      end
    end

    def decr_key_with_expiry(key, expires = 86400)
      newrelic_begin_rescue do
        connection.decr(key)
        connection.expire(key, expires)
      end
    end

    def save_full_hash_in_key_with_expiry(key, value_hash, expires = 86400)
      newrelic_begin_rescue do
        connection.pipelined do
          connection.mapped_hmset(key, value_hash)
          connection.expire(key, expires)
        end
      end
    end

    def remove_multiple_keys(keys = [])
      newrelic_begin_rescue do
        connection.pipelined do
          connection.del(*keys)
        end
      end
    end

    def set_with_nx(key, value, expires = 60)
      newrelic_begin_rescue do
        connection.set(key, value, nx: true, ex: expires)
      end
    end

    def add_to_hash_with_expiry(hash, key, value, expires = 86400)
      newrelic_begin_rescue do
        connection.hset(hash, key, value)
        connection.expire(hash, expires)
      end
    end

    # Lock method with a block (yield)
    def with_lock(key, ttl = 60)
      lock_acquired = set_key_with_expiry(key, ttl, "locked", true)

      raise LockAcquiredError, "Lock already acquired for key: #{key}" unless lock_acquired

      begin
        yield
      ensure
        remove_key(key) # Release lock after execution
      end
    end

    # Check if a lock exists
    def locked?(key)
      key_exists?(key)
    end
  end

  class LockAcquiredError < StandardError; end

  class SpamWatcher < BaseRedis
    @connection = $spam_watcher

    class << self
      # used in imports to calculate the tickets,attachments completed.
      def initialize_node_keys(node)
        add_to_hash(Import::Constants.import_status_hash, "total_#{node}", 0)
        add_to_hash(Import::Constants.import_status_hash, "#{node}_completed", 0)
        add_to_hash(Import::Constants.import_status_hash, "#{node}_queued", 0)
      end
    end
  end

  class RateLimit < BaseRedis
    @connection = $rate_limit
  end
end
