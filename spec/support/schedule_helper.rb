# frozen_string_literal: true
module ScheduleHelper
  # rubocop:disable all
  def create_schedule(frequency:, schedule_data:, name: "Sample Schedule")
    period = Itil::SchedulePeriodic.new(schedule_data: schedule_data, max_no_of_occurrences: schedule_data[:max_no_of_occurrences], schedule_ends_on: schedule_data[:schedule_ends_on])
    @account.schedules.create!(
      name: name,
      frequency: frequency,
      period: period,
      workspace: Workspace.primary_workspace,
      user: User.current
    )
  end

  def create_monthly_schedule(start_hour: 10, start_min: 30, every: 1, hour: 10, min: 30, schedule_ends: Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:never_ends], monthly_schedule_type: Itil::ScheduleConstants::MONTHLY_SCHEDULE_TYPE["itil.schedule.relative.specific_week"], repeat_monthly_week: 2, repeat_monthly_day: 3, start_date: "2025-01-25", on_date: 5, months: ["january", "february", "march", "april", "may"], max_no_of_occurrences: nil, schedule_ends_on: Date.today + 5.months)
    schedule_data = {
      every: every,
      hour: hour,
      min: min,
      start_hour: start_hour,
      start_min: start_min,
      schedule_ends: schedule_ends,
      monthly_schedule_type: monthly_schedule_type,
      repeat_monthly_week: repeat_monthly_week,
      repeat_monthly_day: repeat_monthly_day,
      start_date: start_date,
      on_date: on_date,
      months: months,
      schedule_ends_on: schedule_ends_on,
      max_no_of_occurrences: max_no_of_occurrences
    }
    create_schedule(frequency: Itil::ScheduleConstants::FREQUENCY_KEYS_BY_TOKEN[:monthly], schedule_data: schedule_data)
  end

  def create_weekly_schedule(every: 1, hour: 10, min: 30, schedule_ends: Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:never_ends], start_date: "2025-01-25", on_date: 5, days: ["tuesday","friday"], max_no_of_occurrences: nil, schedule_ends_on: Date.today + 5.months)
    schedule_data = {
      every: every,
      hour: hour,
      min: min,
      schedule_ends: schedule_ends,
      start_date: start_date,
      on_date: on_date,
      days: days,
      schedule_ends_on: schedule_ends_on,
      max_no_of_occurrences: max_no_of_occurrences
    }
    create_schedule(frequency: Itil::ScheduleConstants::FREQUENCY_KEYS_BY_TOKEN[:weekly], schedule_data: schedule_data)
  end

  def create_daily_schedule(every: 1, hour: 10, min: 30, schedule_ends: Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:never_ends], start_date: "2025-01-25", max_no_of_occurrences: nil, schedule_ends_on: Date.today + 5.months)
    schedule_data = {
      every: every,
      hour: hour,
      min: min,
      schedule_ends: schedule_ends,
      start_date: start_date,
      schedule_ends_on: schedule_ends_on,
      max_no_of_occurrences: max_no_of_occurrences
    }
    create_schedule(frequency: Itil::ScheduleConstants::FREQUENCY_KEYS_BY_TOKEN[:daily], schedule_data: schedule_data)
  end

  def create_old_monthly_schedule(every: nil, months: ["january", "march"], on_date: 25, hour: 10, min: 30, schedule_ends: Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:never_ends], max_no_of_occurrences: nil, schedule_ends_on: Date.today + 5.months)
    schedule_data = {
      every: every,      
      months: months,
      hour: hour,
      min: min,
      schedule_ends: schedule_ends,
      on_date: on_date,
      schedule_ends_on: schedule_ends_on,
      max_no_of_occurrences: max_no_of_occurrences
    }
    create_schedule(frequency: Itil::ScheduleConstants::FREQUENCY_KEYS_BY_TOKEN[:monthly], schedule_data: schedule_data)
  end


  def create_yearly_schedule(months: ["january", "march"], on_date: 25, every: 1, hour: 10, min: 30, schedule_ends: Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:never_ends], start_date: "2025-01-25", max_no_of_occurrences: nil, schedule_ends_on: Date.today + 5.months)
    schedule_data = {
      every: every,
      months: months,
      hour: hour,
      min: min,
      schedule_ends: schedule_ends,
      start_date: start_date,
      on_date: on_date,
      schedule_ends_on: schedule_ends_on,
      max_no_of_occurrences: max_no_of_occurrences
    }
    create_schedule(frequency: Itil::ScheduleConstants::FREQUENCY_KEYS_BY_TOKEN[:yearly], schedule_data: schedule_data)
  end

  def create_one_time_schedule(one_time_schedule_date: '2026-03-01', hour: 10, min: 30, start_date: "2026-01-01")
    schedule_data = {
      every: 0,
      hour: hour,
      min: min,
      start_date: start_date,
      one_time_schedule_date: one_time_schedule_date
    }
    create_schedule(frequency: Itil::ScheduleConstants::FREQUENCY_KEYS_BY_TOKEN[:one_time_schedule], schedule_data: schedule_data)
  end
  # rubocop:enable all
end
