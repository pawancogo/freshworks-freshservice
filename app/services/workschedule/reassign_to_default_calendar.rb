# frozen_string_literal: true
module Workschedule
  class ReassignToDefaultCalendar < ApplicationService
    attr_reader :business_calendar_id

    def initialize(business_calendar_id:)
      @business_calendar_id = business_calendar_id
    end

    def call
      reassign_work_schedules_to_default_calendar
      sync_agents_availability_with_default_calendar
    end

    private

    def reassign_work_schedules_to_default_calendar
      current_account.work_schedules.update_all_in_batches(
        { business_calendar_id: default_business_calendar_id },
        { id: work_schedule_ids_to_reassign },
        { exec_method_name: { sync_associated_agents_to_central: nil } }
      )
    end

    def sync_agents_availability_with_default_calendar
      return unless current_account.itsm_agent_availability?
      ::BusinessHour::AgentsAvailabilityUpdater.new(business_calendar_id: default_business_calendar_id).call
    end

    def work_schedule_ids_to_reassign
      current_account.work_schedules.where(business_calendar_id: business_calendar_id).ids
    end

    def default_business_calendar_id
      current_account.default_business_calendar.id
    end
  end
end
