# frozen_string_literal: true
module BusinessHour
  module TimeScore
    class Updater
      attr_reader :business_calendar, :days, :day_type, :action

      def initialize(business_calendar:, days:, day_type:, action:)
        @business_calendar = business_calendar
        @days = days
        @day_type = day_type
        @action = action
      end

      def call
        day_timescores.each do |key, value|
          sync_to_redis(key, value)
        end
      end

      private

      def day_timescores
        ScoreBuilderFactory.build(business_calendar, day_type, days, action).call
      end

      def sync_to_redis(key, value)
        args = [key, value]
        args << 1.month.to_i if dst_day_type? && action == :update

        RedisUtil.send(action, *args)

      rescue => e
        TaggedLogWriter.error( 
          msg: "Error syncing day score: key=#{key}, value=#{value}, error=#{e.message}\n #{e.backtrace.join("\n")}", 
          tag: "BusinessCalendarRedisTimescoreUpdate - #{Account.current.id}" )
      end

      private

      def dst_day_type?
        day_type.start_with?("dst_")
      end
    end
  end
end
