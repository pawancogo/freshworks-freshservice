# frozen_string_literal: true

module IntelligentAssignment
  class AgentDataService < ApplicationService
    attr_reader :agent_ids

    def initialize(agent_ids: [])
      @agent_ids = Array(agent_ids)
    end

    def call
      fetch_agents_by_ids
    end

    private

    def fetch_agents_by_ids
      return {} if agent_ids.empty?

      Account.current.technicians
        .includes(:work_schedule)
        .select("users.id, users.email, coalesce(concat(users.name,' ',users.string_uc02), users.name) as name, users.string_uc05, users.work_schedule_id")
        .where(id: agent_ids)
        .index_by(&:id)
        .transform_values { |agent| ::UserBlueprint.render_as_hash(agent, view: :route_iq_agent_data) }
    end
  end
end
