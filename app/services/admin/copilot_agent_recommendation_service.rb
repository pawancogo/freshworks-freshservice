# frozen_string_literal: true

module Admin
  class CopilotAgentRecommendationService
    THIRTY_DAYS_AGO = -> { 30.days.ago }

    attr_reader :account, :user

    def initialize(account:, user: nil)
      @account = account
      @user = user
    end

    def call(limit:)
      return { agents: account.agents.none, ticket_counts: {} } if limit.blank? || limit <= 0

      result = fetch_agents_with_metrics(limit)
      { agents: result[:agents], ticket_counts: result[:ticket_counts] }
    rescue => e
      Rails.logger.error "[CopilotAgentRecommendationService] Error: #{e.message}"
      { agents: account.agents.none, ticket_counts: {} }
    end

    private

    def fetch_agents_with_metrics(limit)
      base_agents = build_base_agents_query
      agent_user_ids = base_agents.pluck(:user_id).compact
      return { agents: account.agents.none, ticket_counts: {} } if agent_user_ids.blank?

      aggregated_results = build_ticket_query(agent_user_ids, limit)
      aggregated_results = add_zero_ticket_results(aggregated_results, agent_user_ids, limit)
      return { agents: account.agents.none, ticket_counts: {} } if aggregated_results.blank?

      process_aggregated_results(aggregated_results, base_agents)
    rescue => e
      Rails.logger.error "[CopilotAgentRecommendationService] Error fetching agents with metrics: #{e.message}"
      { agents: account.agents.none, ticket_counts: {} }
    end

    def build_base_agents_query
      account.agents.full_time_agents.where.not(user_id: account.copilot_enabled_users + (user&.id ? [user.id] : []))
    end

    def build_ticket_query(agent_user_ids, limit)
      # Query resolved/closed tickets created in the last 30 days for specified agents
      # Groups by responder_id to aggregate ticket count per agent
      # Order by ticket count (descending - highest count first)
      # Returns array of [responder_id, ticket_count] tuples
      Helpdesk::Ticket
        .resolved_and_closed_tickets
        .where(account_id: account.id, responder_id: agent_user_ids)
        .where(created_at: THIRTY_DAYS_AGO.call..)
        .group(:responder_id)
        .order('COUNT(helpdesk_tickets.id) DESC')
        .limit(limit)
        .pluck(:responder_id, 'COUNT(helpdesk_tickets.id)')
    end

    def add_zero_ticket_results(ticket_results, all_agent_user_ids, limit)
      return ticket_results if ticket_results.count >= limit

      agents_with_tickets = ticket_results.map { |row| row[0].to_i }
      agents_without_tickets = all_agent_user_ids - agents_with_tickets
      needed_count = limit - ticket_results.count
      return ticket_results if needed_count <= 0

      zero_ticket_results = agents_without_tickets
        .first(needed_count)
        .map { |user_id| [user_id, 0] }

      ticket_results + zero_ticket_results
    end

    def process_aggregated_results(aggregated_results, base_agents)
      responder_user_ids = aggregated_results.map { |row| row[0].to_i }
      return account.agents.none if responder_user_ids.blank?

      agents_by_user_id = load_agents_by_user_id(base_agents, responder_user_ids)
      return account.agents.none if agents_by_user_id.blank?

      ticket_counts_by_agent_id = build_ticket_counts_hash(aggregated_results, agents_by_user_id)
      agent_ids_in_order = ticket_counts_by_agent_id.keys
      return account.agents.none if agent_ids_in_order.blank?

      agents = load_agents_in_order(base_agents, agent_ids_in_order)
      attach_ticket_counts_to_agents(agents, ticket_counts_by_agent_id)

      { agents: agents, ticket_counts: ticket_counts_by_agent_id }
    end

    def load_agents_by_user_id(base_agents, responder_user_ids)
      base_agents.where(user_id: responder_user_ids).index_by(&:user_id)
    end

    def build_ticket_counts_hash(aggregated_results, agents_by_user_id)
      aggregated_results.each_with_object({}) do |(responder_id, count), h|
        agent = agents_by_user_id[responder_id]
        h[agent.id] = (count || 0).to_i if agent
      end
    end

    def load_agents_in_order(base_agents, agent_ids_in_order)
      sanitized_ids = agent_ids_in_order.map(&:to_i).join(',')
      base_agents.where(id: agent_ids_in_order).includes(:user).reorder(
        Arel.sql("FIELD(agents.id, #{sanitized_ids})")
      )
    end

    def attach_ticket_counts_to_agents(agents, ticket_counts_by_agent_id)
      agents.each do |agent|
        agent.define_singleton_method(:tickets_resolved_count) { ticket_counts_by_agent_id[agent.id] || 0 }
      end
    end
  end
end
