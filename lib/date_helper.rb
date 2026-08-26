# frozen_string_literal: true

# Defines a set of methods to handle date related computations
class DateHelper
  class << self
    # Helper to parse date from strings
    # @param date [String] The input string to be parsed
    # Returns - Date in iso8601 format if it is a valid date
    #           nil if invalid date
    # Value of date can be
    #   1. Valid date
    #   2. Invalid date
    #   3. Epoch milliseconds ("1606393251878.5928" or "1606393251878")
    #   4. Epoch seconds ("1606393251.87860" or "1606393251")
    #   5. Date in integer format but not epoch ("20210313230315059")
    #   6. Invalid mysql date is sent ("640441301-02-05 03:14:19"). This is considered
    #      as a valid date object in Ruby's DateTime. But mysql only accepts dates
    #      ranging from '1000-01-01' to '9999-12-31'
    def parse(date)
      parsed_date = begin
        DateTime.parse(date)
      rescue StandardError
        nil
      end
      parsed_date = parse_from_epoch(date) if parsed_date.nil? && float?(date)
      return nil unless valid_mysql_date?(parsed_date)

      parsed_date.iso8601
    end

    # Helper to check if a date is in iso8601 format
    # @param date [String] The input string to be validated
    # Returns - true if the value is a valid ISO8601 date, false otherwise
    # @example
    #   SaasBoot::DateHelper.iso8601?('2018-01-01') # => true
    #   SaasBoot::DateHelper.iso8601?('2018-01-32') # => false
    #   SaasBoot::DateHelper.iso8601?(nil) # => false
    #   SaasBoot::DateHelper.iso8601?('random') # => false
    def iso8601?(date)
      !!DateTime.iso8601(date)
    rescue ArgumentError
      false
    end

    # Helper to convert Timestamps/time values from seconds to milliseconds
    # @param time_in_seconds [Numeric] The time to be converted as an Integer/Float
    # Returns - Converted time to milliseconds as integer. decimals will be removed
    #           returns the input value for other type of input
    def convert_to_milliseconds(time_in_seconds)
      return time_in_seconds unless time_in_seconds.is_a?(Numeric)

      (time_in_seconds * 1000).to_i
    end

    # Helper to format datetime values to a specific timezone and format
    # If timezone is not provided, UTC is taken as default
    # If format is not provided, datetime will be converted to UTC
    # If format is provided, datetime will be returned in specified format
    # @param datetime [DateTime] The time to be formatted
    # @param format [String] The format
    # @param timezone [String] The timezone
    # Returns - Formatted time
    def format_time(datetime:, format: nil, timezone: 'UTC')
      datetime_in_timezone = datetime.in_time_zone(timezone)
      return datetime_in_timezone unless format

      datetime_in_timezone.strftime(format)
    end

    private

    def parse_from_epoch(epoch)
      int = epoch.to_i
      # Time.at cannot handle epoch milliseconds. We have to convert it to epoch seconds.
      seconds = (int % 10_000_000_000 == int) ? epoch.to_f : epoch.to_f / 1000
      Time.at(seconds).getlocal
    end

    # Mysql only accepts dates ranging from '1000-01-01' to '9999-12-31'
    def valid_mysql_date?(date)
      return false if date.nil?

      date.year >= 1000 && date.year <= 9999
    end

    def float?(date)
      Float(date) && true
    rescue StandardError
      false
    end
  end
end
