# frozen_string_literal: true
module BusinessHour
  module TimeScore
    class WorkdayScoreBuilder < BaseScoreBuilder
      private

      def start_score(day)
        weekly_score(business_calendar.beginning_of_workday(day), day)
      end

      def end_score(day)
        weekly_score(business_calendar.end_of_workday(day), day)
      end

      def weekly_score(time, day)
        UtcTimeScoreCalculator.weekly_score(format_time_string(time, day))
      end

      def start_key
        Redis::RedisKeys::BUSINESS_HOUR_ON % { shard_name: shard_name }
      end

      def end_key
        Redis::RedisKeys::BUSINESS_HOUR_OFF % { shard_name: shard_name }
      end

      def member(day)
        "#{business_calendar.account_id}:#{business_calendar.id}:#{day}"
      end

      def format_time_string(time, day)
        time = Time.zone.parse(time).strftime('%I:%M %p') # stripping out seconds as end time can be 11:59:59 pm
        "#{BusinessCalendar::WEEKDAY_HUMAN_LIST[day]} #{time} UTC#{utc_offset}".upcase
      end
    end
  end
end
