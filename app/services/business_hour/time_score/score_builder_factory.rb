# frozen_string_literal: true
module BusinessHour
  module TimeScore
    class ScoreBuilderFactory
      def self.build(business_calendar, day_type, days, action)
        case day_type.to_sym
        when :workday
          WorkdayScoreBuilder.new(business_calendar: business_calendar, days: days, action: action)
        when :dst_workday
          DstWorkdayScoreBuilder.new(business_calendar: business_calendar, days: days, action: action)
        when :holiday
          HolidayScoreBuilder.new(business_calendar: business_calendar, days: days, action: action)
        when :dst_holiday
          DstHolidayScoreBuilder.new(business_calendar: business_calendar, days: days, action: action)
        else
          raise ArgumentError, "Unsupported day_type: #{day_type}"
        end
      end
    end
  end
end
