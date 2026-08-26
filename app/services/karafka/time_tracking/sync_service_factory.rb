# frozen_string_literal: true

module Karafka
  module TimeTracking
    # Factory class to build the appropriate service class based on the event type
    class SyncServiceFactory
      # Builds the appropriate service class based on the event type
      def self.build(event:, payload:)
        Karafka::TimeTracking::TimeEntryService.new(event: event, payload: payload)
      end
    end
  end
end
