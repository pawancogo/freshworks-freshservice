# frozen_string_literal: true
module Workschedule
  class CallbacksHandler < ApplicationService
    attr_reader :work_schedule, :action, :agent_central_sync_class, :timescore_updater_class

    def initialize(work_schedule:, action:, timescore_updater_class: CalendarTimescoreUpdater, agent_central_sync_class: SyncAgentsToCentral)
      @work_schedule = work_schedule
      @action = action
      @agent_central_sync_class = agent_central_sync_class
      @timescore_updater_class = timescore_updater_class
    end

    def execute
      sync_calendar_timescores
      sync_agents_to_central
      update_agents_availability
    rescue => err
      log_error(err)
    end

    private

    def sync_calendar_timescores
      timescore_updater_class.new(work_schedule: work_schedule, action: action).call
    end

    def sync_agents_to_central
      return unless business_calendar_changed?

      agent_central_sync_class.new(work_schedule: work_schedule).call
    end

    def update_agents_availability
      return unless current_account.itsm_agent_availability?

      enqueue_availability_update(business_calendar_id) if calendar_updated_or_members_added?
      enqueue_availability_update(default_calendar_id) if destroyed_or_members_removed?
    end

    def enqueue_availability_update(business_calendar_id)
      SidekiqWorker.enqueue(::BusinessHour::UpdateAgentsAvailability, { business_calendar_id: business_calendar_id })
    end

    def business_calendar_changed?
      work_schedule.saved_change_to_business_calendar_id?
    end

    def business_calendar_id
      work_schedule.business_calendar_id
    end

    def default_calendar_id
      current_account.default_business_calendar.id
    end

    def calendar_updated_or_members_added?
      business_calendar_changed? || work_schedule.added_members
    end

    def destroyed_or_members_removed?
      work_schedule.destroyed? || work_schedule.removed_members
    end

    def log_error(err)
      TaggedLogWriter.error(
        msg: "Error while executing callbacks for work_schedule #{work_schedule.id} -  #{err.message} \n #{err.backtrace.join("\n")}",
        tag: "WorkscheduleCallbacks - #{current_account.id}"
      )
    end
  end
end
