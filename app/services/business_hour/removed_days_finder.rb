# frozen_string_literal: true
module BusinessHour
  class RemovedDaysFinder
    attr_reader :business_calendar

    def initialize(business_calendar:)
      @business_calendar = business_calendar
    end

    def call
      previous_days - current_days
    end

    private

    def current_days
      (day_type == :workday) ? current_weekdays : current_holidays
    end

    def previous_days
      (day_type == :workday) ? previous_weekdays : previous_holidays
    end

    def current_holidays
      business_calendar.holiday_data.map(&:first)
    end

    def current_weekdays
      business_calendar.weekdays
    end

    def previous_holidays
      (business_calendar.previous_changes.dig('holiday_data', 0) || []).map(&:first)
    end

    def previous_weekdays
      business_calendar.previous_changes.dig('business_time_data', 0, 'weekdays') || []
    end

    def day_type
      @_day_type ||= business_calendar.fullweek ? :holiday : :workday
    end
  end
end
