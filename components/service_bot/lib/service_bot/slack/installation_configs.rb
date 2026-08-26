# frozen_string_literal: true
module ServiceBot
  module Slack
    module InstallationConfigs
      def self.states_key
        Redis::RedisKeys::SERVICEBOT_STATES % { channel_type: :slack, account_id: Account.current.id, user_id: User.current.id }
      end

      def self.states
        JSON.parse(BaseRedis.get_key(states_key) || "{}").with_indifferent_access
      end

      def self.expire!
        BaseRedis.remove_key(states_key)
      end
    end
  end
end
