# frozen_string_literal: true

module Ticket
  class AgentSuggestionService < ApplicationService
    attr_reader :workspace, :entity, :skip_suggestion_update, :blueprint, :options
    FILTERS = %w(sla_in_business_hour workspace_id group_id).freeze

    def initialize(workspace:, entity:, skip_suggestion_update: false, options: {})
      @workspace = workspace
      @entity = entity
      @skip_suggestion_update = skip_suggestion_update
      @blueprint = Ticket::TicketBlueprint
      @options = options
    end

    def call
      ::IntelligentAssignment::Public::AgentSuggestionService.new(workspace: workspace, entity: entity, skip_suggestion_update: skip_suggestion_update, blueprint: blueprint, suggestion_update_service: Ticket::SuggestionUpdateService, filters: FILTERS, options: options).call
    end
  end
end
