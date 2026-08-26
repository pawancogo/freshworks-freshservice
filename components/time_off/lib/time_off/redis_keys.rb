# frozen_string_literal: true
module TimeOff
  class RedisKeys
    TIME_OFF_START = "TIME_OFF_%{account_id}_START"
    TIME_OFF_END = "TIME_OFF_%{account_id}_END"

    class << self
      def time_off_start(account_id: Account.current&.id)
        raise ArgumentError, "account_id is required" unless account_id
        TIME_OFF_START % { account_id: account_id }
      end

      def time_off_end(account_id: Account.current&.id)
        raise ArgumentError, "account_id is required" unless account_id
        TIME_OFF_END % { account_id: account_id }
      end
    end
  end
end
