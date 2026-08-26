# frozen_string_literal: true

module Freddy
  class CopilotConsumer < ApplicationConsumer
    def consume_message
      return unless allowed_payload_types.include?(@event)

      Karafka::Freddy::SyncService.call(event: @event, payload: payload)
    end

    def allowed_payload_types
      ::Freddy::CopilotConstants::EVENT_PAYLOAD_TYPES
    end
  end
end
