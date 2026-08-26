# frozen_string_literal: true

module Journeys
  # Status constants for journey request activities
  # These represent the lifecycle states of activities within a journey request
  module JourneyRequestActivityStatus
    TO_BE_INITIATED = 0
    IN_PROGRESS = 1
    COMPLETED = 2
    SKIP_IN_PROGRESS = 3
    SKIPPED = 4
    CANCELLATION_IN_PROGRESS = 5
    CANCELLED = 6
    FAILED = 7

    def self.to_h
      constants.each_with_object({}) do |const, hash|
        value = const_get(const)
        hash[value] = const
      end
    end

    # Helper to check if status is a terminal/end status
    def self.terminal_statuses
      [COMPLETED, SKIPPED, CANCELLED, FAILED]
    end

    # Helper to get all active/in-progress statuses
    def self.active_statuses
      [TO_BE_INITIATED, IN_PROGRESS, SKIP_IN_PROGRESS, CANCELLATION_IN_PROGRESS]
    end
  end
end
