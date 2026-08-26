# frozen_string_literal: true

class RedisLuaScriptRegistry
  @script_sha_cache = {}

  def self.eval(redis:, script_key:, script:, keys:, argv:)
    retry_count = 0
    begin
      sha = @script_sha_cache[script_key] ||= redis.script(:load, script)
      redis.evalsha(sha, keys: keys, argv: argv)
    rescue Redis::BaseError => e
      Rails.logger.error "Redis Error for script #{script_key}: #{e.message} | Account ID: #{Account.current.id}"
      if e.message.include?('NOSCRIPT No matching script')
        @script_sha_cache.delete(script_key)
        retry_count += 1
        retry if retry_count < 3 # retry when the script loaded into cache is invalidated'
        Rails.logger.error "Retry exhausted: #{script_key}, Account: #{ Account.current.id }"
      end
    end
  end
end
