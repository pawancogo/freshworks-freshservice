# frozen_string_literal: true

module Escalation
  module Helpers
    # Stateless helpers for group id ↔ agent id on escalations (+ag_list+): workspace cache,
    # +agent_groups+ pluck, and request-scoped master maps for all policy levels in one query.
    # Cached on +Current.escalation_agent_group_list+ (same RequestStore pattern as +Current.agent_group_list+ in SLA).
    # Callers use {.calculate_agents_for_xla_level} (+Escalation::Xla::Base#calculate_agents_from_groups+ delegates there).
    module GroupAgentResolution
      class << self
        def calculate_agents_for_xla_level(escalation, entity:, escalation_config:)
          agents_id = []
          return agents_id unless escalation.try(:[], :ag_list).is_a?(Array)

          group_id_to_user_ids = master_group_id_to_user_ids(
            workspace: entity.workspace,
            escalation_config: escalation_config
          )
          escalation[:ag_list].each do |group_id|
            agents_id.concat(group_id_to_user_ids[group_id.to_i] || [])
          end
          agents_id
        end

        private

        def agent_id_from_groups(workspace, group_ids)
          return {} if group_ids.blank?

          cached_groups = workspace.groups_from_cache.select { |g| group_ids.include?(g.id) }
          return {} if cached_groups.empty?

          notif_true_ids = cached_groups.filter_map { |g| g.id if g.observer_notification == true }
          notif_false_ids = cached_groups.filter_map { |g| g.id if g.observer_notification == false }

          rows = agent_group_pluck_rows(workspace, notif_true_ids, notif_false_ids)
          group_user_rows_to_hash(rows)
        end

        def master_group_id_to_user_ids(workspace:, escalation_config:)
          Current.escalation_agent_group_list ||= begin
            all_group_ids = collect_all_ag_list_group_ids(escalation_config)
            agent_id_from_groups(workspace, all_group_ids)
          end
        end

        def collect_all_ag_list_group_ids(escalation_config)
          escalation_config.each_value.each_with_object([]) do |raw, acc|
            next unless raw.is_a?(Hash)

            acc.concat(Array(raw['ag_list']).map(&:to_i))
          end.uniq
        end

        def agent_group_pluck_rows(workspace, notif_true_ids, notif_false_ids)
          rows = []
          rows.concat(workspace.agent_groups.where(group_id: notif_true_ids).pluck(:group_id, :user_id)) if notif_true_ids.any?
          if notif_false_ids.any?
            rows.concat(
              workspace.agent_groups.where(group_id: notif_false_ids, observer: false).pluck(:group_id, :user_id)
            )
          end
          rows
        end

        def group_user_rows_to_hash(rows)
          rows.each_with_object({}) do |(gid, uid), acc|
            (acc[gid] ||= []) << uid
            acc[gid].uniq!
          end
        end
      end
    end
  end
end
