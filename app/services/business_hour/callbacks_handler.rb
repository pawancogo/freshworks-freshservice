# frozen_string_literal: true
module BusinessHour
  class CallbacksHandler < ApplicationService
    attr_reader :business_calendar, :action

    def initialize(business_calendar:, action:)
      @business_calendar = business_calendar
      @action = action
    end

    def execute
      case action
      when :update
        handle_update_callbacks
      when :destroy
        handle_destroy_callbacks
      end
    rescue => err
      log_error(err)
    end

    private

    def handle_update_callbacks
      return unless business_hour_configs_updated?

      update_agents_availability_based_on_config
      sync_day_timescores
    end

    def handle_destroy_callbacks
      return unless work_schedules_associated?

      reassign_work_schedules_to_default_calendar
      sync_day_timescores
    end

    def reassign_work_schedules_to_default_calendar
      SidekiqWorker.enqueue(ReassignWorkSchedulesToDefaultCalendar, { business_calendar_id: business_calendar.id })
    end

    def update_agents_availability_based_on_config
      return unless current_account.itsm_agent_availability?
      SidekiqWorker.enqueue(UpdateAgentsAvailability, { business_calendar_id: business_calendar.id })
    end

    def sync_day_timescores
      SyncCalendarDayTimescore.new(business_calendar: business_calendar).call
    end

    def business_hour_configs_updated?
      work_schedules_associated? && (business_calendar.saved_change_to_business_time_data? || business_calendar.saved_change_to_time_zone? || business_calendar.saved_change_to_holiday_data?)
    end

    def work_schedules_associated?
      business_calendar.work_schedules.exists?
    end

    def log_error(err)
      TaggedLogWriter.error(
        msg: "Error while executing #{action} callbacks for business_calendar #{business_calendar.id} -  #{err.message} \n #{err.backtrace.join("\n")}",
        tag: "BusinessCalendarCallbacks - #{current_account.id}"
      )
    end
  end
end
