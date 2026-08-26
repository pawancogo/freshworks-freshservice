# frozen_string_literal: true
module AgentAvailability
  module Account
    class BusinessCalendarFetcher
      attr_reader :redis_key, :time, :day_type, :score_range_calculator_class

      def initialize(redis_key:, time:, day_type:, score_range_calculator_class: TimeScoreRangeCalculator)
        @redis_key = redis_key
        @time = time
        @day_type = day_type
        @score_range_calculator_class = score_range_calculator_class
      end

      def call
        BusinessCalendarUtil.group_by_account_id(account_with_business_calendars)
      end

      private

      def account_with_business_calendars
        start_score, end_score = calculate_score_range
        BusinessHour::RedisUtil.zrangebyscore(redis_key, start_score, end_score)
      end

      def calculate_score_range
        score_range_calculator_class.calculate(time: time, day_type: day_type)
      end
    end
  end
end
