# frozen_string_literal: true
module BusinessCalendarHelper
  def normalize_end_time_of_day(working_hours, day)
    working_hours_for_day = working_hours[day.to_s].transform_keys(&:to_sym)
    working_hours_for_day[:end_of_workday] = '11:59:59 pm' if start_time_of_day?(working_hours_for_day[:end_of_workday])
    working_hours_for_day
  end

  private

  def start_time_of_day?(time)
    ['12:00 am', '0:00 am'].include?(time)
  end
end
