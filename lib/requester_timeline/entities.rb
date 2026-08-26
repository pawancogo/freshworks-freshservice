# frozen_string_literal: true

module RequesterTimeline
  module Entities
    REGISTRY = {
      'ticket_create' => RequesterTimeline::Entities::Ticket,
      'ticket_update' => RequesterTimeline::Entities::Ticket,
      'document_update' => RequesterTimeline::Entities::Document,
      'journey_request_entity_create' => RequesterTimeline::Entities::Journey
    }.freeze

    def self.handler_for(payload_type)
      REGISTRY[payload_type]
    end

    def self.supported?(payload_type)
      REGISTRY.key?(payload_type)
    end
  end
end
