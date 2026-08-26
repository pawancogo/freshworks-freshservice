# frozen_string_literal: true

module InstanceManagement
  module Modules
    class WorkspacePermissionConfiguration < InstanceManagement::Core::Configuration
      def scoper
        Workspace.current.workspace_privileges.joins(:user).where(users: { helpdesk_agent: true, deleted: false })
      end

      def export(model)
        WorkspacePrivilegeBlueprint.render_as_hash(model, view: :config_export)
      end

      def import(record, api_name, model_hash, import_options = {})
        agent = Agent.find(resolve(:AgentConfiguration, model_hash[:user]))
        workspace_privilege = agent.user.workspace_privileges.find_by(workspace_id: Workspace.current.display_id)

        unless workspace_privilege
          workspace_privilege = agent.user.workspace_privileges.create!(
            workspace_id: Workspace.current.display_id,
            skip_user_workspace_addition_email: !!import_options[:account_clone],
            api_name: api_name
          )
        end
        member_ids = (model_hash[:member_of] || []).map { |api_name| resolve(:AgentGroupConfiguration, api_name) }.compact
        observer_ids = (model_hash[:observer_of] || []).map { |api_name| resolve(:AgentGroupConfiguration, api_name) }.compact
        groups_roles_info_param = {
          workspace_id: Workspace.current.display_id,
          member_of: member_ids,
          observer_of: observer_ids,
          roles: extract_roles_info(model_hash[:roles_info]),
          agent_id: resolve(:AgentConfiguration, model_hash[:user])
        }

        Agents::MapGroupsAndRoles.new(User.current, groups_roles_info_param).update_agent
        import_result(:completed, workspace_privilege)
      end

      private

      def extract_roles_info(roles_info)
        roles = []
        roles_info.each do |role_info|
          role_scope = role_info[:scope]
          role_id = resolve(:RoleConfiguration, role_info[:role])
          if role_scope == User::SCOPE_MAPPING_TOKEN_BY_KEY[:spec_g]
            role_info[:groups].each do |group_api_name|
              group_id = resolve(:AgentGroupConfiguration, group_api_name)
              roles << { role_id: role_id, scope: role_scope, group_id: group_id, workspace_id: Workspace.current.display_id }
            end
          else
            roles << { role_id: role_id, scope: role_scope, group_id: nil, workspace_id: Workspace.current.display_id }
          end
        end
        roles
      end

      def construct_hyperlink(model)
        "/agents/#{model.user.agent.id}"
      end

      def fallback_url(_workspace_id)
        '/agents'
      end
    end
  end
end
