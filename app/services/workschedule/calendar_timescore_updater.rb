# frozen_string_literal: true
module Workschedule
  class CalendarTimescoreUpdater < ApplicationService
    attr_reader :work_schedule, :action, :timescore_updater_class

    def initialize(work_schedule:, action:, timescore_updater_class: BusinessHour::TimeScore::Updater)
      @work_schedule = work_schedule
      @action = action
      @timescore_updater_class = timescore_updater_class
    end

    def call
      update_or_remove_calendar_timescores
    rescue => e
      Rails.logger.tagged("BusinessCalendarTimescoreUpdate - #{current_account.id}") { Rails.logger.error("Error while updating day timescores for workschedule business calendar -  #{e.message} \n #{e.backtrace.join("\n")}") }
    end

    private

    def update_or_remove_calendar_timescores
      case action
      when :destroy
        remove_calendar_timescores(current_calendar)
      when :update, :create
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
  end
end
