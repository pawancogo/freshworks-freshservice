# frozen_string_literal: true

module Dst
  # Invoked by the recurring Kairos job (Feb 1 and sep 1) to reseed all DST cohort
  # one-off schedules. Calls NextTransitionPlanner to derive cohorts and schedule each in Kairos.
  class TransitionScheduleWorker < BaseWorker
    sidekiq_options queue: :schedule_in_kairos, retry: 3

    def perform(args = {})
      planner_options = { to_invoke: 'dst_transition_timescore_update' }
      Dst::NextTransitionPlanner.new(**planner_options).schedule_all_from_used_timezones
    end
  end
end
