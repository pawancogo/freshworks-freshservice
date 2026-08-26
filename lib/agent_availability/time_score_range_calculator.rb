# frozen_string_literal: true
module AgentAvailability
  class TimeScoreRangeCalculator
    # Normalizes times into consistent 15-minute scoring ranges for Redis queries
    # Handles two distinct scoring systems:
    # - Weekly timeline (for weekdays, starting Sunday 00:00 UTC)
    # - Yearly timeline (for holidays, starting January 1st 00:00 UTC)

    # Time windows follow this below pattern:
    # time window  start-endtime
    # 2:00          1:59-2:13
    # 2:15          2:14-2:28
    # 2:30          2:29-2:43
    # 2:45          2:44-2:58

    class << self
      def calculate(time:, day_type:)
        raise ArgumentError, 'Time must be a valid Time object' unless time.is_a?(Time)

        window_start, window_end = calculate_time_window(time)
        convert_to_scores(window_start, window_end, day_type)
      end

      private

      # Returns a 15-minute time window surrounding the given time,
      # with the start adjusted 1 minute early and end adjusted 2 minutes early
      # 1. For exact times ending in (:14, :29, :44, :59) - uses current minute as start
      #    Example: 10:14 → 10:14-10:28
      # 2. For all other times - creates window around nearest 15-min block
      #    Example: 10:17 → 10:14-10:28 (aligned to 10:15 block)
      def calculate_time_window(time)
        if time.min % 15 == 14
          [time.utc, (time + 14.minutes).utc]
        else
          window_for_current_15_min_block(time)
        end
      end

      # Aligns to nearest 15-min block (e.g., 10:17 → 10:15 block)
      # Window starts 1 min before block (10:14)
      # Ends 13 min after block start (10:28)
      def window_for_current_15_min_block(time)
        block_start = beginning_of_current_15_min_block(time)
        [block_start - 1.minute, block_start + 13.minutes].map(&:utc)
      end

      # Gets the start of the current 15-minute block (floor)
      # Example: 10:17 → 10:15
      def beginning_of_current_15_min_block(time)
        Time.zone.at((time.to_i / 900) * 900)
      end

      def convert_to_scores(start_time, end_time, day_type)
        if day_type == 'holiday'
          calculate_holiday_scores(start_time, end_time)
        else
          calculate_weekday_scores(start_time, end_time)
        end
      end

      def calculate_holiday_scores(start_time, end_time)
        [
          UtcTimeScoreCalculator.yearly_score(format_holiday_time(start_time)),
          UtcTimeScoreCalculator.yearly_score(format_holiday_time(end_time))
        ]
      end

      def calculate_weekday_scores(start_time, end_time)
        [
          UtcTimeScoreCalculator.weekly_score(format_weekday_time(start_time)),
          UtcTimeScoreCalculator.weekly_score(format_weekday_time(end_time))
        ]
      end

      def format_holiday_time(time)
        time.strftime('%b %d %I:%M %p UTC%:z')
      end

      def format_weekday_time(time)
        time.strftime('%A %I:%M %p UTC%:z')
      end
    end
  end
end
