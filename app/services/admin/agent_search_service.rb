# frozen_string_literal: true

module Admin
  class AgentSearchService
    THIRTY_DAYS_AGO = -> { 30.days.ago }

    attr_reader :account, :user, :search_term

    def initialize(account:, user: nil, search_term:)
      @account = account
      @user = user
      @search_term = search_term.to_s
    end

    def call
      return empty_result if @search_term.blank?

      active_agent_users = perform_agent_search
        .then { |results| filter_active_agents(results) }

      return empty_result if active_agent_users.blank?

      build_result(active_agent_users)
    rescue StandardError => e
      Rails.logger.error "[AgentSearchService] search_term=#{@search_term.truncate(50)} error=#{e.class} message=#{e.message}"
      empty_result
    end

    private

    def es_params
      {
        account_id: @account.id,
        search_term: @search_term,
        user_exclude_id: @user&.id
      }
    end

    def query_handler_params
      {
        account_id: @account.id,
        context: :agents_global_search,
        exact_match: false,
        es_models: {
          'user' => {
            model: 'User',
            associations: [:avatar, :agent]
          }
        },
        current_page: 1,
        offset: 0,
        types: ['user'],
        es_params: es_params
      }
    end

    def perform_agent_search
      query_handler = Search::V2::QueryHandler.new(query_handler_params)
      query_handler.query_results
    rescue => e
      Rails.logger.error "Error performing agent search: #{e.message}"
      []
    end

    def filter_active_agents(search_results)
      # Filter to exclude deactivated and occasional agents, include only full-time IT agents
      search_results.select { |u| valid_agent_user?(u) && u.id != @user&.id }
    end

    def valid_agent_user?(user)
      user&.it_agent? && !user.deactivated_agent? && !user.occasional_agent?
    end

    def build_result(active_agent_users)
      user_ids = active_agent_users.map(&:id)
      agents_metrics = calculate_ticket_metrics(user_ids)
      agents_data = build_agents_data(active_agent_users, agents_metrics, @account.copilot_enabled_users)

      { agents: agents_data, total: agents_data.size }
    end

    def calculate_ticket_metrics(user_ids)
      return {} if user_ids.blank?

      Helpdesk::Ticket
        .resolved_and_closed_tickets
        .where(account_id: @account.id, responder_id: user_ids)
        .where(created_at: THIRTY_DAYS_AGO.call..)
        .group(:responder_id)
        .count(:id)
        .transform_values { |count| { count: count } }
    rescue StandardError => e
      Rails.logger.error "Error calculating ticket metrics: #{e.message}"
      {}
    end

    def build_agents_data(search_results, agents_metrics, copilot_user_ids)
      search_results.filter_map do |user|
        agent = user.agent

        metrics = agents_metrics[user.id] || { count: 0 }

        {
          id: agent.id,
          name: user&.name,
          email: user&.email,
          avatar_url: user&.avatar_url,
          tickets_resolved: metrics[:count],
          has_freddy_copilot_license: copilot_user_ids.include?(user.id)
        }
      end
    rescue StandardError => e
      Rails.logger.error "Error building agents data: #{e.message}"
      []
    end

    def empty_result
      {
        agents: [],
        total: 0
      }
    end
  end
end
