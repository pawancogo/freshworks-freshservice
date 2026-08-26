# frozen_string_literal: true

module IntelligentAssignment
  module Public
    class AgentSuggestionPreviewService < ::IntelligentAssignment::AgentSuggestPreviewService
      attr_reader :workspace, :entity, :policy, :blueprint, :filters

      def initialize(workspace:, entity:, policy:, blueprint:, filters:)
        super(workspace: workspace, entity: entity, policy: policy, blueprint: blueprint, filters: filters)
      end

      def call
        result = super
        handle_response(result)
      end

      private

      def handle_response(result)
        response = result[:response]
        response = populate_agent_info(response)
        response
      end

      def populate_agent_info(response)
        agents_data = response.dig(:meta, :agents)
        return response if agents_data.blank?

        agent_ids = agents_data.filter_map { |agent_data| agent_data[:id] }
        agents_by_id = IntelligentAssignment::AgentDataService.new(agent_ids: agent_ids).call

        response[:meta][:agents] = agents_data.map do |agent_data|
          agent = agents_by_id[agent_data[:id]]
          next agent_data unless agent

          agent_data.merge(agent)
        end
        response
      end
    end
  end
end
