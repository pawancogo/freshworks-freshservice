# frozen_string_literal: true
class UtcTimeScoreCalculator
  # This utility converts time-based strings to a standardized UTC timeline by calculating minute-based scores
  # for both weekly and yearly times, considering UTC offsets. It ensures consistency across timezones.
  #
  # Usage Example:
  # UtcTimeScoreCalculator.weekly_score("Monday 09:30 AM UTC+05:30") => 1680 minutes
  # UtcTimeScoreCalculator.yearly_score("Jan 26 03:00 PM UTC+05:30") => 36,570 minutes.

  DEFAULT_YEAR = 2000
  MINUTES_IN_DAY = 1440
  MINUTES_IN_WEEK = 7 * MINUTES_IN_DAY
  YEARLY_FORMAT = '%Y %b %d %I:%M %p UTC%:z'.freeze
  WEEKLY_FORMAT = '%A %I:%M %p UTC%:z'.freeze

  class << self
    def weekly_score(weekly_time_str)
      time = parse_weekly_time(weekly_time_str)
      minutes_from_week_start(time)
    end

    def yearly_score(yearly_time_str)
      time = parse_yearly_time(yearly_time_str)
      minutes_from_year_start(time)
    end

    private

    def parse_weekly_time(time_str)
      DateTime.strptime(time_str, WEEKLY_FORMAT)
    end

    def parse_yearly_time(time_str)
      time = DateTime.strptime("#{DEFAULT_YEAR} #{time_str}", YEARLY_FORMAT).utc # prepending year to ensures dates like "Feb 29" parse correctly even in non-leap years.
      time.change(year: DEFAULT_YEAR) # prevent UTC offsets shifts into previous / next years
    end

    # Converts a yearly time string to the number of minutes since the start of the year (January 1st 00:00 UTC)
    # Example: For January 26, 2000, 9:30 AM:(UTC time)
    # - Jan 26 is the 26th day of the year (2000) = 25 full days.
    # - Minutes from the start of the year =  25 * 1440 = 36,000 minutes.
    # - Minutes since midnight on Jan 26, 2000, 9:30 AM = 9 * 60 + 30 = 570 minutes.
    # - Total = 36,000 + 570 = 36,570 minutes.
    def minutes_from_year_start(time)
      minutes_from_year_start_to_today = (time.yday - 1) * MINUTES_IN_DAY
      minutes_from_year_start_to_today + minutes_since_day_start(time)
    end

    # Converts a weekly time string to the number of minutes since the start of the week (Sunday 00:00 UTC)
    # Example: For Monday 09:30 AM UTC+05:30:
    # - The 2nd day of the week (Monday) = 1 full day.
    # - Minutes from the start of the week = 1 * 1440 = 1440 minutes.
    # - Minutes since midnight on Monday 09:30 AM = 9 * 60 + 30 = 570 minutes.
    # - UTC offset = +05:30 => 330 minutes.
    # - Total = 1440 + 570 - 330 = 1680 minutes.
    def minutes_from_week_start(time)
      minutes_from_week_start_to_today = Date::DAYNAMES.index(time.strftime('%A')) * MINUTES_IN_DAY
      utc_offset_in_minutes = time.utc_offset / 60
      total_minutes = minutes_from_week_start_to_today + minutes_since_day_start(time) - utc_offset_in_minutes
      total_minutes % MINUTES_IN_WEEK # Wraps around to stay within 1-week duration
    end

    def minutes_since_day_start(time)
      (time.hour * 60) + time.min
    end
  end
end
