# frozen_string_literal: true
module InstanceManagement
  class UserRolesInfoTransformer < InstanceManagementTransformer
    def transform(result_hash, workspace_privilege, options = {})
      all_user_roles = workspace_privilege.user.user_roles.where(workspace_id: workspace_privilege.workspace_id)
      roles_info = all_user_roles.includes(%i[role group]).group_by { |usr_role| [usr_role.role, usr_role.scope] }.map do |(role, scope), user_roles|
        group_api_names = user_roles.map { |user_role| construct_dependency(user_role.group) }.compact
        { role: construct_dependency(role), scope: scope, groups: group_api_names }
      end

      tranform_member(result_hash, workspace_privilege)
      transform_observer(result_hash, workspace_privilege)
      result_hash.merge!({ roles_info: roles_info })
    end

    def tranform_member(result_hash, ws_priv)
      agent_groups = ws_priv.user.agent_groups.members_of_agent_workspace(ws_priv.workspace_id)
      result_hash[:member_of] = agent_groups.map { |agent_group| construct_dependency(agent_group.group) }
    end

    def transform_observer(result_hash, ws_priv)
      agent_groups = ws_priv.user.agent_groups.observer_of_agent_workspace(ws_priv.workspace_id)
      result_hash[:observer_of] = agent_groups.map { |agent_group| construct_dependency(agent_group.group) }
    end
  end
end
