# frozen_string_literal: true
class Asset::RedisManagedAssetsCount
  extend Redis::OthersRedis

  class << self
    def compute(is_increment, assets_limit)
      retry_count = 0
      begin
        account = Account.current
        redis_key = Itil::RedisKeys::TOTAL_ASSETS % { account_id: account.id }
        lua_args = [assets_limit, is_increment]
        if exists?(redis_key)
          return true unless valid_operation?(account, redis_key, is_increment)
        else
          lua_args << account.itil_subscription.total_managed_assets
        end
        @@redis_lua_script_sha ||= $redis_others.script(:load, lua_script)
        $redis_others.evalsha(@@redis_lua_script_sha, [redis_key], lua_args)
      rescue Redis::BaseError => e
        Rails.logger.tagged("RedisManagedAssetsCount") { Rails.logger.error "Error occurred for the redis operation. Error #{e.message} | Account #{Account.current.id}" }
        if e.message =~ /NOSCRIPT No matching script/
          @@redis_lua_script_sha = nil
          retry_count += 1
          retry if retry_count < 3 # retry when the script loaded into cache is invalidated'
          Rails.logger.tagged("RedisManagedAssetsCount") { Rails.logger.error "Retry exhausted to load LUA script, Account: #{ Account.current.id }" }
          raise ActiveRecord::Rollback
        end
      end
    end

    def valid_operation?(account, redis_key, is_increment)
      return true if is_increment || get_others_redis_key(redis_key).to_i > 0
      Rails.logger.tagged("RedisManagedAssetsCount") { Rails.logger.error "Invalid attempt to decrement while the count is 0; Account ID: #{account.id}" }
      remove_others_redis_key(redis_key)
      false
    end

    def lua_script
      <<-LUA
        local count
        if redis.call('EXISTS', KEYS[1]) ~= 1 then
          redis.call('SET', KEYS[1], ARGV[3])
        end
        if ARGV[2] == 'true' then
          count = redis.call('GET', KEYS[1])
          count = tonumber(count)
          if count < tonumber(ARGV[1]) then
            redis.call('INCR', KEYS[1])
            -- increment only if the count is within the allocated assets limit
          else
            return false
          end
        else
          redis.call('DECR', KEYS[1])
        end
        return true
      LUA
    end

    # new pricing v2 methods - start
    def compute_v2(is_increment, assets_limit, value)
      retry_count = 0
      begin
        account = Account.current
        redis_key = Itil::RedisKeys::TOTAL_ASSETS % { account_id: account.id }
        lua_args = [assets_limit, is_increment, value]
        if exists?(redis_key)
          return true unless valid_operation?(account, redis_key, is_increment)
        else
          lua_args << account.itil_subscription.total_managed_assets
        end
        @@redis_lua_script_v2_sha ||= $redis_others.script(:load, lua_script_v2)
        $redis_others.evalsha(@@redis_lua_script_v2_sha, [redis_key], lua_args)
      rescue Redis::BaseError => e
        Rails.logger.tagged("RedisManagedAssetsCount") { Rails.logger.error "Error occurred for the redis operation. Error #{e.message} | Account #{Account.current.id}" }
        if e.message.include?('NOSCRIPT No matching script')
          @@redis_lua_script_v2_sha = nil
          retry_count += 1
          retry if retry_count < 3 # retry when the script loaded into cache is invalidated
          Rails.logger.tagged("RedisManagedAssetsCount") { Rails.logger.error "Retry exhausted to load LUA script, Account: #{ Account.current.id }" }
          raise ActiveRecord::Rollback
        end
      end
    end

    def lua_script_v2
      <<-LUA
        local count
        if redis.call('EXISTS', KEYS[1]) ~= 1 then
          redis.call('SET', KEYS[1], ARGV[4])
        end
        if ARGV[2] == 'true' then
          count = redis.call('GET', KEYS[1])
          count = tonumber(count)
          if count < tonumber(ARGV[1]) then
            redis.call('INCRBYFLOAT', KEYS[1], ARGV[3])
            -- increment only if the count is within the allocated assets limit
          else
            return false
          end
        else
          redis.call('INCRBYFLOAT', KEYS[1], ARGV[3])
        end
        return true
      LUA
    end

    # new pricing methods - end
  end
end
