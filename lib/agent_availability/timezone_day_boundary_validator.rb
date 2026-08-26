# frozen_string_literal: true
module AgentAvailability
  class TimezoneDayBoundaryValidator
    BOUNDARY_MINUTES = 15

    class << self
      # Checks if the current time is near start/end of day in any timezone
      def near_start_or_end_of_day?(time)
        raise ArgumentError, 'Time must be a valid Time object' unless time.is_a?(Time)

        unique_offset_timezones.any? do |timezone|
          local_time = time.in_time_zone(timezone)
          near_start_of_day?(local_time) || near_end_of_day?(local_time)
        end
      end

      private

      def unique_offset_timezones
        ActiveSupport::TimeZone.all.uniq(&:utc_offset)
      end

      # This method checks if the given time is within the first 15 minutes of the day
      # i.e., if the time is between 00:00 and 00:15.
      def near_start_of_day?(time)
        time.hour.zero? && time.min < BOUNDARY_MINUTES
      end

      # This method checks if the given time is within the last 15 minutes of the day
      # i.e., if the time is between 23:45 and 23:59.
      def near_end_of_day?(time)
        time.hour == 23 && time.min > (60 - BOUNDARY_MINUTES)
      end
    end
  end
end
