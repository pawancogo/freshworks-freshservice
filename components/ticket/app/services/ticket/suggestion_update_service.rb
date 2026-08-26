# frozen_string_literal: true

module Ticket
  class SuggestionUpdateService < ApplicationService
    attr_reader :ticket, :policy_id, :suggestion_applied, :skip_suggestion_update
    def initialize(entity:, policy_id:, suggestion_applied:, skip_suggestion_update: false)
      @ticket = entity
      @policy_id = policy_id
      @suggestion_applied = suggestion_applied
      @skip_suggestion_update = skip_suggestion_update
    end

    def call
      skip_suggestion_update? ? assign_suggestion : update_suggestion
    end

    private

    def skip_suggestion_update?
      skip_suggestion_update && suggestion_applied
    end

    def assign_suggestion
      ticket.schema_less_ticket.assign_attributes(suggestion_params)
    end

    def update_suggestion
      ticket.schema_less_ticket.update(suggestion_params)
    end

    def suggestion_params
      {assignment_policy_id: policy_id, irp_agent_suggestion_applied: suggestion_applied}
    end
  end
end
