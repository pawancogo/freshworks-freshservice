# frozen_string_literal: true
module Journeys
  module JourneyRequestStatus
    INITIATED = 0
    IN_PROGRESS = 1
    COMPLETED = 2
    FAILED = 3
    CANCELLATION_IN_PROGRESS = 4
    CANCELLED = 5
    DELETION_IN_PROGRESS = 6
    DELETED = 7
    EXPIRED = 8

    def self.to_h
      constants.each_with_object({}) do |const, hash|
        value = const_get(const)
        hash[value] = const
      end
    end
  end
end
