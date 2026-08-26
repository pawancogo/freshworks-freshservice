# frozen_string_literal: true
module BusinessHour
  module TimeScore
    class HolidayScoreBuilder < BaseScoreBuilder
      START_TIME = '12:00 AM'.freeze
      END_TIME = '11:59 PM'.freeze
      DEFAULT_LEAP_YEAR = 2000

      private

      def start_score(day)
        yearly_score(day, START_TIME)
      end

      def end_score(day)
        yearly_score(day, END_TIME)
      end

      def yearly_score(day, time_str)
        UtcTimeScoreCalculator.yearly_score("#{day} #{time_str} UTC#{utc_offset}")
      end

      def start_key
        Redis::RedisKeys::FULLWEEK_BUSINESS_HOUR_HOLIDAY_ON % { shard_name: shard_name }
      end

      def end_key
        Redis::RedisKeys::FULLWEEK_BUSINESS_HOUR_HOLIDAY_OFF % { shard_name: shard_name }
      end

      def member(day)
        "#{business_calendar.account_id}:#{business_calendar.id}:#{format_date(day)}"
      end

      def format_date(date_str)
        # Predefined leap year (e.g., 2000) is added to ensure "Feb 29" is always valid.
        # Without this, Date.parse would fail in non-leap years (e.g., 2023).
        Date.parse("#{date_str} #{DEFAULT_LEAP_YEAR}").strftime('%m-%d')
      end
    end
  end
end
