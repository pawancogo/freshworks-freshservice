# frozen_string_literal: true

module IntelligentAssignment
  class AgentSuggestService
    attr_reader :workspace, :entity, :preview, :blueprint, :filters, :options

    AGENT_SUGGESTION_BLUEPRINT_VIEW = :route_agent_suggest
    POLICY_CONFIGURATION_DATA_BLUEPRINT_VIEW = :policy_configuration_data
    BUSINESS_HOUR_FILTER_KEY = 'sla_in_business_hour'.freeze

    def initialize(workspace:, entity:, preview: false, blueprint: nil, filters:, validator: nil, options: {})
      @validator = validator || IntelligentAssignment::EntityWorkspaceValidator.new(
        workspace: workspace,
        entity: entity,
        preview: preview,
        blueprint: blueprint
      )
      @validator.validate!
      @workspace = workspace
      @entity = entity
      @preview = preview
      @blueprint = blueprint
      @filters = filters.dup
      @options = options
    end

    def call
      policy = find_matching_policy
      return no_matching_policy_response if policy.nil?
      assign_skill_to_ticket if should_assign_skill_to_ticket?
      response = fetch_suggested_agent(policy)
      response_body(response, policy)
    end

    private

    def find_matching_policy
      PolicyMatcherService.new(entity, workspace).find_matching_policy
    end

    def fetch_suggested_agent(policy)
      request_payload = construct_payload(policy)
      result = IntelligentAssignment::RouteIq::FindAgentService.new(
        payload: request_payload,
        path: end_point_path,
        options: options
      ).call
      response = JSON.parse(result)
      response.deep_symbolize_keys!
      response
    end

    def construct_payload(policy)
      remove_sla_in_business_hour_filter if policy.assign_to_all_agents?
      {
        task: blueprint.render_as_hash(entity, { view: AGENT_SUGGESTION_BLUEPRINT_VIEW }),
        policy: IntelligentAssignment::PolicyBlueprint.render_as_hash(policy, { view: POLICY_CONFIGURATION_DATA_BLUEPRINT_VIEW }),
        filter: filters
      }
    end

    def response_body(response, policy)
      {
        status: response.empty? ? :no_response : :suggestion_response,
        response: response,
        policy_id: policy.id
      }
    end

    def no_matching_policy_response
      {
        status: :no_matching_policy
      }
    end

    def end_point_path
      preview ? 'suggest-agent-preview' : 'suggest-agent'
    end

    def remove_sla_in_business_hour_filter
      filters.delete(BUSINESS_HOUR_FILTER_KEY)
    end

    def should_assign_skill_to_ticket?
      entity.is_a?(Helpdesk::Ticket) && entity.skill_id.blank? && Account.current.agent_skills_configured? && FreddyConfigs.agent_skill_routing_enabled?
    end

    def assign_skill_to_ticket
      ::SkillCore::Skills::SkillExecuteAssignmentService.new(ticket: entity).call
    end
  end
end
