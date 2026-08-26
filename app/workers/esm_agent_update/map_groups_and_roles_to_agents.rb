# frozen_string_literal: true
class EsmAgentUpdate::MapGroupsAndRolesToAgents < BaseWorker
  sidekiq_options queue: :random_jobs

  def perform(args)
    begin
      set_current_user args
      params = args[:params]
      removed_workspace_ids = args[:removed_workspace_ids] || []
      params.each do |workspace_id, data|
        data.each do |agent_id, record_data|
          record_data.symbolize_keys!
          record_data.merge!(agent_id: agent_id, workspace_id: workspace_id, workspace_privilege_removed: removed_workspace_ids.include?(workspace_id))
          if Account.current.msp_client_acl?
            map_multi_ws_groups_and_roles(record_data)
          else
            map_groups_and_roles(record_data)
          end
        end
      end
    rescue => e
      NewRelic::Agent.notice_error(e)
    end
  end

  def map_multi_ws_groups_and_roles(record_data)
    if record_data[:roles].present?
      roles_by_workspace = record_data[:roles].group_by { |role| role[:workspace_id] }
      roles_by_workspace.each do |workspace_id, workspace_roles|
        record_data.merge!(workspace_id: workspace_id, roles: workspace_roles)
        Agents::MapGroupsAndRoles.new(User.current, record_data.slice(:workspace_id, :observer_of, :member_of, :roles, :agent_id, :workspace_privilege_removed)).update_agent
      end
    else
      map_groups_and_roles(record_data)
    end
  end

  def map_groups_and_roles(record_data)
    Agents::MapGroupsAndRoles.new(User.current, record_data.slice(:workspace_id, :observer_of, :member_of, :roles, :agent_id, :workspace_privilege_removed)).update_agent
  end
end
