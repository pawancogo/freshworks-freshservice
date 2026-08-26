# frozen_string_literal: true
module BusinessHour
  module TimeScore
    class DstHolidayScoreBuilder < HolidayScoreBuilder
      private

      def start_key
        Redis::RedisKeys::FULLWEEK_BUSINESS_HOUR_HOLIDAY_DST_ON % { shard_name: shard_name }
      end

      def end_key
        Redis::RedisKeys::FULLWEEK_BUSINESS_HOUR_HOLIDAY_DST_OFF % { shard_name: shard_name }
      end
    end
  end
end
