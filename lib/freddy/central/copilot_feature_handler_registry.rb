# frozen_string_literal: true

module Freddy
  module Central
    # Per-action handler keys. For :update, only keys listed in UPDATE_HANDLER_KEYS are considered when
    # matching request params (one toggle per request).
    module CopilotFeatureHandlerRegistry
      HANDLER_CLASS_NAMES = {
        similar_incident_suggester: 'SimilarIncidentSuggester',
        ticket_field_suggester: 'TicketFieldSuggester'
      }.freeze

      CREATE_HANDLER_KEYS = %i[similar_incident_suggester ticket_field_suggester].freeze
      UPDATE_HANDLER_KEYS = %i[similar_incident_suggester ticket_field_suggester].freeze
      DESTROY_HANDLER_KEYS = %i[similar_incident_suggester ticket_field_suggester].freeze

      HANDLERS_BY_ACTION = {
        create: CREATE_HANDLER_KEYS,
        destroy: DESTROY_HANDLER_KEYS
      }.freeze
    end
  end
end
