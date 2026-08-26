# frozen_string_literal: true

module BusinessHour
  module CalendarTimescoreHelper
    class << self
      def build_days_and_type(calendar)
        if calendar.fullweek
          [calendar.holiday_data.map(&:first), :holiday]
        else
          [calendar.weekdays, :workday]
        end
      end

      def process_calendar(calendar)
        days, day_type = build_days_and_type(calendar)
        return if days.blank?

        yield(calendar, days, day_type)
      end
    end
  end
end
