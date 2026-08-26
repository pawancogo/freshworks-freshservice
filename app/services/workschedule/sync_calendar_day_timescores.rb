# frozen_string_literal: true
module Workschedule
  class SyncCalendarDayTimescores < ApplicationService
    attr_reader :work_schedule, :timescore_updater_class

    def initialize(work_schedule:, timescore_updater_class: BusinessHour::TimeScore::Updater)
      @work_schedule = work_schedule
      @timescore_updater_class = timescore_updater_class
    end

    def call
      update_or_remove_calendar_timescores
    rescue => err
      log_error(err)
    end

    private

    def update_or_remove_calendar_timescores
      if work_schedule.destroyed?
        remove_calendar_timescores(current_calendar)
      elsif business_calendar_updated?
        remove_calendar_timescores(prev_calendar)
        update_calendar_timescores(current_calendar)
      end
    end

    def update_calendar_timescores(calendar)
      return if calendar_has_multiple_workschedules?(calendar)
      timescore_updater_class.new(business_calendar: calendar, day_type: calendar_day_type(calendar), action: :update, days: calendar_days(calendar)).call
    end

    def remove_calendar_timescores(calendar)
      return if calendar.nil? || calendar_has_multiple_workschedules?(calendar)
      timescore_updater_class.new(business_calendar: calendar, day_type: calendar_day_type(calendar), action: :remove, days: calendar_days(calendar)).call
    end

    def calendar_has_multiple_workschedules?(calendar)
      calendar.work_schedules.where.not(id: work_schedule.id).exists?
    end

    def current_calendar
      work_schedule.business_calendar
    end

    def business_calendar_updated?
      work_schedule.saved_change_to_business_calendar_id?
    end

    def calendar_days(calendar)
      calendar.fullweek ? calendar.holiday_data.map(&:first) : calendar.weekdays
    end

    def calendar_day_type(calendar)
      calendar.fullweek ? :holiday : :workday
    end

    def prev_calendar
      return @_prev_calendar if defined?(@_prev_calendar)

      prev_calendar_id = work_schedule.saved_change_to_business_calendar_id&.first
      @_prev_calendar = prev_calendar_id ? current_account.business_calendar.find_by(id: prev_calendar_id) : nil
    end

    def log_error(err)
      TaggedLogWriter.error(
        msg: "Error while updating day timescores for workschedule business calendar -  #{err.message} \n #{err.backtrace.join("\n")}",
        tag: "BusinessCalendarTimescoreUpdate - #{current_account.id}"
      )
    end
  end
end
