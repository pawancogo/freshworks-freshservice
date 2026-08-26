# frozen_string_literal: true

module Admin
  class CopilotUsageResponseBuilder
    attr_reader :account, :scoper_result, :items, :per_page, :page, :ticket_counts

    def initialize(account:, scoper_result:, items:, per_page:, page:, ticket_counts: {})
      @account = account
      @scoper_result = scoper_result
      @items = items
      @per_page = per_page
      @page = page
      @ticket_counts = ticket_counts
    end

    def call
      result = {
        license_info: build_license_info,
        created_at: fetch_copilot_stats[:created_at],
        agents: build_agents_data,
        agent_ids: scoper_result&.map(&:id) || [],
        total_agents: scoper_result&.count || 0,
        meta: build_meta
      }
      result[:metrics] = build_metrics unless Freddy::CopilotMetricHelper.low_metrics?(account: account, metrics: fetch_copilot_stats)
      result
    rescue => e
      Rails.logger.error "Error building response: #{e.message}"
      default_response
    end

    private

    def default_response
      {
        license_info: { total_purchased: 0, assigned: 0, available: 0 },
        metrics: { total_assisted_tickets: '0', time_saved_hours: '0' },
        created_at: nil,
        agents: [],
        agent_ids: [],
        total_agents: 0,
        meta: build_meta
      }
    end

    def build_license_info
      {
        total_purchased: total_purchased,
        assigned: assigned,
        available: total_purchased - assigned
      }
    end

    def total_purchased
      @total_purchased ||= account.co_pilot_lic_count
    end

    def assigned
      @assigned ||= account.used_co_pilot_count
    end

    def build_metrics
      copilot_stats = fetch_copilot_stats
      {
        total_assisted_tickets: copilot_stats[:total_assisted_tickets_formatted],
        time_saved_hours: copilot_stats[:time_saved_hours_formatted]
      }
    rescue => e
      Rails.logger.error "Error building metrics: #{e.message}"
      {
        total_assisted_tickets: '0',
        time_saved_hours: '0'
      }
    end

    def build_agents_data
      items.filter_map { |agent| build_agent_data(agent) }
    rescue => e
      Rails.logger.error "Error building agents data: #{e.message}"
      []
    end

    def build_agent_data(agent)
      return nil unless agent&.user

      user = agent.user
      tickets_resolved = ticket_counts[agent.id] || (agent.respond_to?(:tickets_resolved_count) ? agent.tickets_resolved_count : 0)

      {
        id: agent.id,
        name: user&.name,
        email: user&.email,
        avatar_url: user&.avatar_url,
        tickets_resolved: tickets_resolved
      }
    rescue => e
      Rails.logger.error "Error building agent data for agent #{agent&.id}: #{e.message}"
      nil
    end

    def build_meta
      {
        per_page: per_page,
        max_per_page: ApiConstants::DEFAULT_PAGINATE_OPTIONS[:max_per_page],
        page: page,
        offset: ApiConstants::DEFAULT_PAGINATE_OPTIONS[:offset]
      }
    end

    def fetch_copilot_stats
      @copilot_stats ||= begin
        stats_key = Redis::RedisKeys::COPILOT_METRIC_CALCULATION_STATS % { account_id: account.id }
        stats = BaseRedis.get_full_hash(stats_key) || {}
        {
          total_assisted_tickets: stats.fetch('total_assisted_tickets', 0).to_i,
          total_assisted_tickets_formatted: stats.fetch('total_assisted_tickets_formatted', '0'),
          time_saved_hours_formatted: stats.fetch('time_saved_hours_formatted', '0'),
          created_at: stats['created_at']
        }
      end
    rescue => e
      Rails.logger.error "Error fetching copilot stats: #{e.message}"
      {
        total_assisted_tickets: 0,
        total_assisted_tickets_formatted: '0',
        time_saved_hours_formatted: '0',
        created_at: nil
      }
    end
  end
end
