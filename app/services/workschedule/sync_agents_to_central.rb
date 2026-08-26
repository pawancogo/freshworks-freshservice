# frozen_string_literal: true
module Workschedule
  class SyncAgentsToCentral < ApplicationService
    attr_reader :work_schedule

    def initialize(work_schedule:)
      @work_schedule = work_schedule
    end

    def call
      update_and_push_agents_to_central
    end

    private

    def update_and_push_agents_to_central
      current_account.agents.update_all_in_batches(
        { updated_at: Time.zone.now },
        { user_id: associated_user_ids },
        { exec_method_name: { push_to_central_v2: nil } }
      )
    end

    def associated_user_ids
      work_schedule.users.ids
    end
  end
end
