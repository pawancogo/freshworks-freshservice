# frozen_string_literal: true

module TaskManagement
  # Consumer for the checklist topic :'task-service-checklist'.
  # Handles payload types: checklist_template_mapping_create, _update, _destroy.
  class ChecklistConsumer < ApplicationConsumer
    ALLOWED_PAYLOAD_TYPES = ::Karafka::TaskManagement::Constants::CHECKLIST_PAYLOAD_TYPES

    def consume_message
      return unless ALLOWED_PAYLOAD_TYPES.include?(@event)
      return unless Account.current.esm_agent_checklist?

      Karafka::TaskManagement::SyncService.call(event: @event, payload: @payload)
    end
  end
end
