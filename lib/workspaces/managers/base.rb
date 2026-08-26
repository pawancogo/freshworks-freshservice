# frozen_string_literal: true
module Workspaces
  module Managers
    module Base
      def self.cached_sole_manager_workspaces(user_id)
        ::Workspaces::Managers::Cache.sole_manager_workspaces.dig(user_id) || []
      end

      # @param [Symbol] license_type
      # @return [Array<Integer>] Returns the essential role IDs for the given agent type. Builds and caches it first time.
      def self.cached_default_role_ids(license_type)
        validate_license_type!(license_type)
        agent_type = RolesHandler.cloud_based_agent_type(license_type)
        RolesHandler.map_manager_role_names_to_ids(Agent::WORKSPACE_MANAGER_DEFAULT_ROLES[agent_type])
      end

      def self.can_be_a_manager?(license_type, agent_roles)
        validate_license_type!(license_type)
        RolesHandler.manager_roles_exists?(license_type, agent_roles)
      end

      # Promotes or demotes the workspace manager based on the agent's roles in the workspace.
      # @param [Agent] agent The agent whose roles are being checked.
      # @param [Array<Integer>] user_roles_in_ws The role ids of the user in the workspace.
      # @param [WorkspacePrivilege] workspace_privilege The workspace privilege to be updated.
      # @return [void]
      def promote_or_demote_ws_manager(agent, user_roles_in_ws, workspace_privilege)
        return if Account.current.workspaces.single_workspace_mode

        can_agent_be_a_manager = Workspaces::Managers::Base.can_be_a_manager?(agent.license_type.to_sym, user_roles_in_ws)
        can_agent_be_a_manager ? promote_as_ws_manager(workspace_privilege) : demote_ws_manager(workspace_privilege)
      end

      private

      def mark_leader_flag(workspace_privilege)
        workspace_privilege.leader = true
      end
      alias_method :promote_as_ws_manager, :mark_leader_flag

      # Demotes workspace manager by setting leader flag to false
      def demote_ws_manager(workspace_privilege)
        Rails.logger.info("Demoting workspace manager  #{workspace_privilege.user_id} in workspace_id #{workspace_privilege.workspace_id}")
        workspace_privilege.leader = false
      end

      # validator methods
      def self.validate_license_type!(license_type)
        raise ArgumentError, "Invalid agent type: #{license_type}" unless
          Agent::WORKSPACE_MANAGER_DEFAULT_ROLES.key?(license_type)
      end
    end
  end
end
