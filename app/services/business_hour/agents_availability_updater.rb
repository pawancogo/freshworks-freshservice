# frozen_string_literal: true
module BusinessHour
  class AgentsAvailabilityUpdater < ApplicationService
    attr_reader :business_calendar_id, :availability_validator_class, :time_off_finder_class

    def initialize(business_calendar_id:, availability_validator_class: WorkingHoursValidator, time_off_finder_class: TimeOff::Services::TimeOffAgentsFinder)
      @business_calendar_id = business_calendar_id
      @availability_validator_class = availability_validator_class
      @time_off_finder_class = time_off_finder_class
    end

    def call
      update_availability
    end

    private

    def update_availability
      current_account.agents.update_all_in_batches(
        { available: available?, updated_at: Time.zone.now, active_since: Time.zone.now },
        ['user_id IN (?) AND available != ? AND availability_mode = ?', user_ids_to_update, available?, Agent::AVAILABILITY_UPDATE_MODES[:scheduled]],
        { exec_method_name: { update_round_robin_cache: nil, push_to_central_v2: nil } }
      )
    end

    def user_ids_to_update
      associated_user_ids - time_off_user_ids
    end

    def time_off_user_ids
      time_off_finder_class.call
    end

    def associated_user_ids
      current_account.associated_users.active_non_system_and_guest_users.where(work_schedule_id: work_schedule_ids).ids
    end

    def work_schedule_ids
      current_account.work_schedules.where(business_calendar_id: business_calendar_id).ids
    end

    def available?
      return @available if defined?(@available)
      @available = availability_validator_class.new(business_calendar_id: business_calendar_id).valid?
    end
  end
end
