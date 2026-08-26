# frozen_string_literal: true
module BusinessHour
  module TimeScore
    class DstWorkdayScoreBuilder < WorkdayScoreBuilder
      private

      def start_key
        Redis::RedisKeys::BUSINESS_HOUR_DST_ON % { shard_name: shard_name }
      end

      def end_key
        Redis::RedisKeys::BUSINESS_HOUR_DST_OFF % { shard_name: shard_name }
      end
    end
  end
end
