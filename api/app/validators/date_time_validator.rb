class DateTimeValidator < ApiValidator
  ISO_DATE_DELIMITER     = 'T'
  TIME_EXCEPTION_MSG     = 'invalid_sec_or_zone'
  UNHANDLED_HOUR_VALUE   = '24'
  UNHANDLED_SECOND_VALUE = ':60'
  ZONE_PLUS_PREFIX       = '+'
  ZONE_MINUS_PREFIX      = '-'
  ISO_TIME_DELIMITER     = ':'
  FORMAT_EXCEPTION_MSG   = 'invalid_format'
  DATE_FORMAT            = 'yyyy-mm-dd'
  DATE_TIME_FORMAT       = 'yyyy-mm-ddThh:mm:ss±hh:mm'
  BOUNDARY_EXCEPTION_MSG = 'boundary_exceeded'
  MAX_DATE_VALUE = Time.parse('9999-12-31').utc
  MIN_DATE_VALUE = Time.parse('0001-01-01').utc

  def self.valid_date_range?(_value)
    date_value = _value.to_date
    date_value > MIN_DATE_VALUE && date_value < MAX_DATE_VALUE # to make it consistent across internal services
  end

  private

    def invalid?
      !parse_time
    end

    def message
      if value.is_a?(String) && value =~ date_time_regex_for_value && (!DateTimeValidator.valid_date_range?(value) rescue false)
        :invalid_date_value # boundary exceeded message
      else
        :invalid_date
      end
    end

    def custom_error_options
      accepted = options[:only_date] ? :'yyyy-mm-dd' : :'combined date and time ISO8601'
      { accepted: accepted }
    end

    def error_code
      :missing_field if required_attribute_not_defined?
    end

    def parse_time
      # We will accept dates only only in the iso8601 format.This is to avoid cases were other formats may behave unexpectedly.
      # iso8601 expects date to follow the yyyy-mm-ddThh:mm:ss+dddd format, but it does not raise error, if say for "2000"
      # parse is more strict, but it accepts a wide variety of formats say, 3rd Feb 2001 04:05:06 PM
      # Hence we are using both, but still both of them do not handle seconds: 60, hours: 24 and invalid time zones, hence manipulation is done.
      # yyyy-mm-dd, yyyy-mm-ddThh:mm, yyyy-mm-ddThh:mm:ss, yyyy-mm-ddThh:mm:ssZ, yyyy-mm-ddThh:mm:ssz,
      # yyyy-mm-ddThh:mm:ss+hh, yyyy-mm-ddThh:mm:ss-hh, yyyy-mm-ddThh:mm:ss+hhmm, yyyy-mm-ddThh:mm:ss-hhmm
      # yyyy-mm-ddThh:mm:ss+hh:mm, yyyy-mm-ddThh:mm:ss-hh:mm
      DateTime.iso8601(value) && DateTime.parse(value) && iso8601_format
      parse_sec_hour_and_zone(get_time_and_zone) if time_info? # avoid extra call if only date is present
      check_boundary_value # to make it consistent across internal services
      return true
      rescue => e
        Rails.logger.error("API Parse Time Error Value: #{value} Exception: #{e.class} Exception Message: #{e.message}")
        return false
    end

    def check_boundary_value
      raise(ArgumentError, BOUNDARY_EXCEPTION_MSG) if !DateTimeValidator.valid_date_range?(value)
      true
    end

    def iso8601_format
      fail(ArgumentError, FORMAT_EXCEPTION_MSG) unless value =~ date_time_regex_for_value
      true
    end

    def date_time_regex_for_value
      options[:only_date] ? CommonConstants::ISO_DATE_REGEX : CommonConstants::DATE_TIME_REGEX
    end

    def get_time_and_zone
      value.split(ISO_DATE_DELIMITER).last
    end

    def time_info?
      !options[:only_date] && value.include?(ISO_DATE_DELIMITER)
    end

    def parse_sec_hour_and_zone(tz_value) # time_and_zone_value
      fail(ArgumentError, TIME_EXCEPTION_MSG) unless valid_time(tz_value) && valid_zone(tz_value)
    end

    def valid_time(tz_value)
      # only seconds: 60 and hour: 24 needs to be handled here, as all other invalid values would be caught in parse.
      valid_sec(tz_value) && valid_hour(tz_value)
    end

    def valid_sec(tz_value)
      tz_value.exclude?(UNHANDLED_SECOND_VALUE) # :60
    end

    def valid_hour(tz_value)
      tz_value.split(ISO_TIME_DELIMITER).first != UNHANDLED_HOUR_VALUE # if : is absent and T is present parse would have failed.
    end

    def valid_zone(tz_value)
      if tz_value.include?(ZONE_PLUS_PREFIX)
        zone = tz_value.split(ZONE_PLUS_PREFIX).last
      elsif tz_value.include?(ZONE_MINUS_PREFIX)
        zone = tz_value.split(ZONE_MINUS_PREFIX).last
      end
      zone.nil? || validate_zone(zone)
    end

    # skip validation if it is of value from db
    def skip_validation?(validator_options = options)
      # Existing DB values can be in 2 variants - date only (Date) & date with time (Time).
      value.is_a?(Time) || value.is_a?(Date) || super
    end

    def validate_zone(zone)
      # zone has to be in format +hhmm or -hhmm | +hh:mm or -hh:mm | +hh or -hh
      hh = zone[0..1]
      mm = zone[-1..-2] if zone.size != 2
      hh.to_i.between?(0, 23) && mm.to_i.between?(0, 59)
    end
end
