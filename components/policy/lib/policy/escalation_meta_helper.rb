# frozen_string_literal: true

module Policy
  module EscalationMetaHelper
    extend ActiveSupport::Concern

    private

    def load_meta_data
      meta = super
      return meta unless item.respond_to?(:escalations) && item.escalations.present?

      agent_ids, group_ids = collect_escalation_ids
      merge_escalation_agents(meta, agent_ids)
      merge_escalation_groups(meta, group_ids)
      meta
    end

    def collect_escalation_ids
      agent_ids = []
      group_ids = []
      item.escalations.each_value do |level|
        agent_ids.concat(level['agents_id'])
        group_ids.concat(level['ag_list'])
      end
      [agent_ids.map(&:to_i).uniq.reject { |id| id <= 0 }, group_ids.map(&:to_i).uniq]
    end

    def merge_escalation_agents(meta, agent_ids)
      return if agent_ids.blank?

      agents = current_account.agents_from_cache.select { |a| agent_ids.include?(a.user_id) }.to_h { |a| [a.user_id, a.name] }
      meta[:responder_id] = (meta[:responder_id] || {}).merge(agents)
    end

    def merge_escalation_groups(meta, group_ids)
      return if group_ids.blank?

      groups = current_account.groups_from_cache.select { |g| group_ids.include?(g.id) }.to_h { |g| [g.id, g.name] }
      meta[:group_ids] = (meta[:group_ids] || {}).merge(groups)
    end
  end
end
