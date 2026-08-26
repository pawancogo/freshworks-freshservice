# frozen_string_literal: true

module Karafka
  module Itam
    # Factory class to build the appropriate service class based on the event type
    class SyncServiceFactory
      # Maps event patterns to generic service classes
      EVENT_PATTERN_TO_SERVICE = [
        [/_archive_destroy$/, ArchiveEntityDestroyService],
        [/_archive$/, EntityArchiveService],
        [/_destroy$/, EntityDestroyService],
        [/_update$/, EntityUpdateService]
      ].freeze

      def self.build(event:, model:)
        service_class = determine_service_class(event)
        
        unless service_class
          raise "Unknown event type: #{event}. Expected one of: #{::Itam::Constants::ITAM_PAYLOAD_TYPES}"
        end
        
        service_class.new(event: event, model: model)
      end

      private_class_method def self.determine_service_class(event)
        EVENT_PATTERN_TO_SERVICE.each do |pattern, service_class|
          return service_class if event.to_s.match?(pattern)
        end
        nil
      end
    end
  end
end
