# frozen_string_literal: true

module Karafka
  module Freddy
    class ConsumerFactory
      def self.build(event:, payload:)
        class_name = ::Freddy::CopilotConstants::EVENT_SERVICE_MAP[event]
        raise ArgumentError, "Unknown Freddy copilot event: #{event.inspect}" if class_name.blank?

        service_class = "Karafka::Freddy::#{class_name}".safe_constantize
        raise ArgumentError, "Unknown Freddy copilot service: Karafka::Freddy::#{class_name}" if service_class.nil?

        service_class.new(event: event, payload: payload)
      end
    end
  end
end
