# frozen_string_literal: true
module BusinessHour
  class WorkingHoursValidator
    attr_reader :business_calendar, :account

    def initialize(business_calendar_id:, account: ::Account.current)
      @account = account
      @business_calendar = load_calendar(business_calendar_id)
      raise ActiveRecord::RecordNotFound unless @business_calendar
    end

    def valid?
      Time.use_zone(time_zone) do
        return false unless curr_day_in_weekdays?
        return false if holiday_today?
        return true if business_calendar.fullweek

        curr_time_within_working_hours?
      end
    end

    private

    def curr_day_in_weekdays?
      business_calendar.weekdays.include?(current_wday)
    end

    def holiday_today?
      # holiday can be "Jan 01" or "Jan 1"
      holidays.include?(now.strftime('%b %d')) || holidays.include?(now.strftime('%b %-d'))
    end

    def curr_time_within_working_hours?
      workday_start_time = parse_time(business_calendar.beginning_of_workday(current_wday))
      workday_end_time = parse_time(business_calendar.end_of_workday(current_wday))
      now.between?(workday_start_time, workday_end_time)
    end

    def parse_time(time_string)
      Time.zone.parse(time_string)
    end

    def holidays
      business_calendar.holiday_data.map(&:first)
    end

    def time_zone
      business_calendar.time_zone || account.time_zone
    end

    def now
      @now ||= Time.zone.now
    end

    def current_wday
      @current_wday ||= now.wday
    end

    def load_calendar(calendar_id)
      account.business_calendar.find_by(id: calendar_id)
    end
  end
end
