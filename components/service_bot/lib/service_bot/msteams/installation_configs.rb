# frozen_string_literal: true
module ServiceBot
  module Msteams
    module InstallationConfigs
      def self.states_key
        Redis::RedisKeys::SERVICEBOT_STATES % { channel_type: :msteams, account_id: Account.current.id, user_id: User.current.id }
      end

      def self.states
        JSON.parse(BaseRedis.get_key(states_key) || "{}").with_indifferent_access
      end
    end
  end
end
