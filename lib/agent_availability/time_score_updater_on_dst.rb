# frozen_string_literal: true

module AgentAvailability
  class TimeScoreUpdaterOnDst
    class << self
      def call(raw_timezones)
        timezones = normalize_timezones(raw_timezones)

        each_calendar_in(timezones) do |calendar|
          process_calendar(calendar)
        end

        log_completion(timezones)
      end

      private

      def normalize_timezones(raw_timezones)
        raw_timezones.to_s.split(',').map(&:strip)
      end

      def each_calendar_in(timezones)
        Sharding.run_on_all_replicas do
          AccountIterator.each(joins: :subscription) do |account|
            calendars_for(account, timezones).find_each(batch_size: 500) do |calendar|
              yield(calendar)
            end
          end
        end
      end

      def calendars_for(account, timezones)
        account.business_calendar.joins(:work_schedules).where(time_zone: timezones)
      end

      def process_calendar(calendar)
        BusinessHour::CalendarTimescoreHelper.process_calendar(calendar) do |cal, days, day_type|
          update_timescore(cal, days, day_type)
          update_timescore(cal, days, "dst_#{day_type}")
        end
      end


      def update_timescore(calendar, days, day_type)
        BusinessHour::TimeScore::Updater.new(
          business_calendar: calendar,
          days: days,
          day_type: day_type,
          action: :update
        ).call
      end

      def log_completion(timezones)
        TaggedLogWriter.info(
          msg: "DST timescore update completed for timezones=#{timezones.join(',')}",
          tag: "AgentAvailability::TimeScoreUpdaterOnDst"
        )
      end
    end
  end
end