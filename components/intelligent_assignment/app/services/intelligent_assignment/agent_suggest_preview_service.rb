# frozen_string_literal: true

module IntelligentAssignment
  class AgentSuggestPreviewService < AgentSuggestService
    def initialize(workspace:, entity:, policy:, blueprint: nil, filters:, validator: nil)
      super(workspace: workspace, entity: entity, preview: true, blueprint: blueprint, filters: filters, validator: validator)
      @policy = policy
    end

    def call
      response = fetch_suggested_agent(policy)
      response_body(response, policy)
    end

    private

    def end_point_path
      'suggest-agent-preview'
    end
  end
end
