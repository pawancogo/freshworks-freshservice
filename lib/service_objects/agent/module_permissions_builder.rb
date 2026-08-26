# frozen_string_literal: true
module ServiceObjects
  module Agent
    class ModulePermissionsBuilder < ApplicationService
      attr_reader :agent, :modules, :user, :privilege_type

      EDIT_PRIVILEGE_MAPPING = { ticket: :edit_ticket_properties, problem: :edit_problems, change: :edit_changes, release: :edit_releases }.freeze

      def initialize(agent:, modules:, privilege_type: :view)
        @agent = agent
        @user = agent.user
        @modules = modules
        @privilege_type = privilege_type
      end

      def call
        non_global_workspace_privileges.each_with_object({}) do |privilege, result|
          module_permissions = module_permissions_for_workspace(privilege)
          # Only include workspace if agent has privileges for at least one module
          unless module_permissions.empty?
            result[privilege.workspace_id] = {
              workspace_type: privilege.workspace.category_name,
              module_permissions: module_permissions
            }
          end
        end
      end

      private

      def module_permissions_for_workspace(privilege)
        modules.each_with_object({}) do |mod, result|
          privilege_name = get_privilege_for_module(mod)
          mod_scope = privilege.find_scope(mod, false, privilege_name)
          result[mod] = { groups: module_specific_member_groups(privilege, mod, mod_scope) } unless mod_scope.nil?
        end
      end

      def module_specific_member_groups(privilege, mod, mod_scope)
        # For global/assigned/ group scope: return all groups the user is a member of in the workspace
        # For specific group scope: return groups configured in the privileges
        # For nil scope: return empty array (no access
        group_ids = case mod_scope
                      when :spec_group
                        # Check if user also has assigned scope for the same privilege
                        # If yes, return all groups they're member of (broader access)
                        if assigned_scope_for_privilege?(mod, privilege)
                          all_accessible_groups_in_workspace(privilege.workspace_id)
                        else
                          permitted_groups_in_workspace(mod, privilege)
                        end
                      when :all, :group, :assigned
                        all_accessible_groups_in_workspace(privilege.workspace_id)
                      else
                        []
        end
        group_ids - observer_group_ids
      end

      def permitted_groups_in_workspace(mod, privilege)
        privilege_name = get_privilege_for_module(mod)
        user.privileged_groups(privilege_name, privilege.privileges_adv, privilege.workspace_id)
      end

      def all_accessible_groups_in_workspace(workspace_id)
        user.agent_groups_of_workspace(workspace_id).pluck(:group_id)
      end

      def observer_group_ids
        @observer_group_ids ||= agent.observer_group_ids_from_cache
      end

      def non_global_workspace_privileges
        agent.workspace_privileges.non_global.exclude_archived_workspace.includes(:workspace, user: :agent_groups)
      end

      def assigned_scope_for_privilege?(mod, privilege)
        privilege_name = get_privilege_for_module(mod)
        user.has_access?(privilege.privileges_adv[:res], privilege_name)
      end

      def get_privilege_for_module(mod)
        case privilege_type
        when :edit
          EDIT_PRIVILEGE_MAPPING[mod]
        when :view
          CommonConstants::VIEW_PRIVILEGE_MAPPING[mod]
        else
          # Default fallback to view privilege
          CommonConstants::VIEW_PRIVILEGE_MAPPING[mod]
        end
      end
    end
  end
end
