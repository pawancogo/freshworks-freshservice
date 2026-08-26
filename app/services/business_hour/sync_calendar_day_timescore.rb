# frozen_string_literal: true
module BusinessHour
  class SyncCalendarDayTimescore < ApplicationService
    attr_reader :business_calendar, :timescore_updater_class

    def initialize(business_calendar:, timescore_updater_class: TimeScore::Updater)
      @business_calendar = business_calendar
      @timescore_updater_class = timescore_updater_class
    end

    def call
      update_or_remove_timescores
    rescue => err
      log_error(err)
    end

    private

    def update_or_remove_timescores
      case
      when switched_to_fullweek?
        handle_timescore_change_for_fullweek
      when switched_to_weekdays?
        handle_timescore_change_for_weekdays
      when business_calendar_deleted?
        remove_timescores_for_deleted_calendar
      else
        update_timescores_for_current_config
      end
    end

    def handle_timescore_change_for_fullweek
      remove_day_timescores(:workday, weekdays)
      update_day_timescores(:holiday, holidays)
    end

    def handle_timescore_change_for_weekdays
      remove_day_timescores(:holiday, holidays)
      update_day_timescores(:workday, weekdays)
    end

    def update_timescores_for_current_config
      update_day_timescores(day_type, current_days)
      remove_day_timescores(day_type, removed_days) if removed_days.any?
    end

    def remove_timescores_for_deleted_calendar
      remove_day_timescores(day_type, current_days)
    end

    def update_day_timescores(day_type, days)
      timescore_updater_class.new(business_calendar: business_calendar, day_type: day_type, action: :update, days: days).call
    end

    def remove_day_timescores(day_type, days)
      timescore_updater_class.new(business_calendar: business_calendar, day_type: day_type, action: :remove, days: days).call
    end

    def business_calendar_deleted?
      business_calendar.deleted? || business_calendar.destroyed?
    end

    def switched_to_fullweek?
      fullweek_changed? && business_calendar.fullweek
    end

    def switched_to_weekdays?
      fullweek_changed? && !business_calendar.fullweek
    end

    def day_type
      @_day_type ||= business_calendar.fullweek ? :holiday : :workday
    end

    def holidays
      business_calendar.holiday_data.map(&:first)
    end

    def weekdays
      business_calendar.weekdays
    end

    def current_days
      (day_type == :workday) ? weekdays : holidays
    end

    def removed_days
      @_removed_days ||= RemovedDaysFinder.new(business_calendar: business_calendar).call
    end

    def fullweek_changed?
      return @_fullweek_changed if defined?(@_fullweek_changed)

      old_fullweek, new_fullweek = business_calendar.previous_changes.dig('business_time_data', 0, 'fullweek'), business_calendar.previous_changes.dig('business_time_data', 1, 'fullweek')
      @_fullweek_changed = (old_fullweek != new_fullweek)
    end

    def log_error(err)
      TaggedLogWriter.error(
        msg: "Error while updating day timescores for business calendar - #{business_calendar.id} -  #{err.message} \n #{err.backtrace.join("\n")}",
        tag: "BusinessCalendarTimescoreUpdate - #{current_account.id}"
      )
    end
  end
end
