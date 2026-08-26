# frozen_string_literal: true

module Ticket
  class SuggestAndAssignService < Ticket::AgentSuggestionService
    AGENT_ID_KEY = :agent_id
    LEASE_TIME_KEY = :lease_time
    SUGGESTION_STATE_KEY = :suggestion_state
    NO_RESPONSE_SUGGESTION_STATES = %i(no_response no_matching_policy no_active_policy_present sync_in_progress).freeze

    def initialize(workspace:, entity:, options: {})
      super(workspace: workspace, entity: entity, skip_suggestion_update: true, options: options)
    end

    def call
      result = super
      assign_agent_to_ticket(result)
    end

    private

    def assign_agent_to_ticket(result)
      log_response(result)
      return false if NO_RESPONSE_SUGGESTION_STATES.include?(result[SUGGESTION_STATE_KEY])
      retry_suggestion_from_service if lease_time_expired?(result)
      assign_agent(result)
      true
    end

    def log_response(result)
      Rails.logger.info "SuggestAndAssignService: #{result.inspect}"
    end

    def assign_agent(result)
      agent_id = fetch_agent_id(result)
      Ticket::UpdateAgentService.new(ticket: entity, agent_id: agent_id, assigned_via_route_service: true).call
    end

    def retry_suggestion_from_service
      raise StandardError, 'Lease Time expired before assigning to ticket'
    end

    def lease_time_expired?(result)
      lease_time = result.dig(LEASE_TIME_KEY)
      return false if lease_time.nil?
      Time.now.utc.to_f > lease_time
    end

    def fetch_agent_id(result)
      (result.dig(AGENT_ID_KEY).present? && valid_agent_id?(entity.workspace, result.dig(AGENT_ID_KEY).to_i)) ? result.dig(AGENT_ID_KEY).to_i : nil
    end

    def valid_agent_id?(workspace, user_id)
      workspace.agent_exists?(user_id) && agent_belongs_to_group?(workspace, user_id)
    end

    def agent_belongs_to_group?(workspace, user_id)
      return true if entity.group_id.blank?
      workspace.agent_group_exists?(user_id, entity.group_id)
    end
  end
end
