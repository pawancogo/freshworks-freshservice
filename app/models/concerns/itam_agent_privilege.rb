# frozen_string_literal: true
module ItamAgentPrivilege
    def self.clear_itam_agent_privileges_cache(record)
      redis_key = Redis::RedisKeys.key(:itam_agent_privileges, Account.current.id)
      BaseRedis.hdel(redis_key, record.user_id)
    end
end
