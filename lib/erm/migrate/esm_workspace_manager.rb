# frozen_string_literal: true

module Erm
  module Migrate
    class EsmWorkspaceManager
      def self.post_execute!(_args = {})
        account = Account.current
        return true unless account.multi_workspace_mode? && account.mode == AccountConstants::ITSM_ACCOUNT_MODE

        essential_role_ids = fetch_essential_roles(account)
        essential_role_ids_values = essential_role_ids.values
        return true unless essential_role_ids.key?(Itil::RolesConstants::WORKSPACE_ADMIN_ROLE_NAME)
        workspaces = account.workspaces
                            .where.not(template_type: Workspace::TEMPLATE_TYPE[:global])
        workspaces_by_id = workspaces.index_by(&:display_id)
        workspace_privileges = account.workspace_privileges
                                 .where(workspace_id: workspaces_by_id.keys)
                                 .index_by { |wp| [wp.user_id, wp.workspace_id] }
        stats = {
          processed_users: 0,
          eligible_leaders: 0,
          already_leader: 0,
          errors: []
        }
        # Step 1: Load relevant user roles with user and agent preloaded
        user_roles = UserRole
                       .includes(user: :agent)
                       .where(role_id: essential_role_ids_values)
        users_by_id = user_roles.map(&:user).uniq.index_by(&:id)
        user_workspace_roles = user_roles.group_by { |ur| [ur.user_id, ur.workspace_id] }

        user_workspace_roles.each do |(user_id, ws_id), roles|
          stats[:processed_users] += 1
          begin
            process_leader_assignment!(user_id, ws_id, roles, users_by_id, workspaces_by_id, workspace_privileges, essential_role_ids, stats, account)
          rescue StandardError => e
            Rails.logger.error("Erm::Migrate::EsmWorkspaceManager[Account #{account.id}]: Error processing user #{user_id} in workspace #{ws_id} - #{e.class}: #{e.message}")
            stats[:errors] << { user_id: user_id, workspace_id: ws_id, error: e.message }
          end
        end

        Rails.logger.info("Erm::Migrate::EsmWorkspaceManager[Account #{account.id}]:   Migration Summary for Account ##{account.id} — Users processed: #{stats[:processed_users]}, Leaders updated: #{stats[:eligible_leaders]}, Already leaders: #{stats[:already_leader]}, Errors: #{stats[:errors].size}")
        true
      end

      private

      def self.fetch_essential_roles(account)
        account.roles
               .where(name: [
                 Itil::RolesConstants::IT_SUPERVISOR_ROLE_NAME,
                 Itil::RolesConstants::WORKSPACE_ADMIN_ROLE_NAME,
                 Itil::RolesConstants::B_TEAM_SUPERVISOR
               ])
               .pluck(:name, :id)
               .to_h
      end

      def self.process_leader_assignment!(user_id, ws_id, roles, users_by_id, workspaces_by_id, workspace_privileges, essential_role_ids, stats, account)
        user = users_by_id[user_id]
        raise "User not found for user_id #{user_id}" unless user
        agent = user.agent
        raise "Missing agent/license_type for user #{user.id} in workspace #{ws_id}" unless agent
        workspace = workspaces_by_id[ws_id]
        raise "Workspace not found for ID #{ws_id}" unless workspace
        wp = workspace_privileges[[user_id, ws_id]]
        raise "No WorkspacePrivilege for user #{user.id} in workspace #{ws_id}" unless wp
        if wp.leader?
          stats[:already_leader] += 1
          return
        end
        role_ids_in_ws = roles.map(&:role_id)
        return unless role_ids_in_ws.include?(essential_role_ids[Itil::RolesConstants::WORKSPACE_ADMIN_ROLE_NAME])
        return unless eligible_for_leadership?(agent, workspace, role_ids_in_ws, essential_role_ids)
        wp.update!(leader: true)
        stats[:eligible_leaders] += 1
      end
      def self.eligible_for_leadership?(agent, workspace, role_ids, essential_role_ids)
        has_it_sup = role_ids.include?(essential_role_ids[Itil::RolesConstants::IT_SUPERVISOR_ROLE_NAME])
        has_biz_sup = role_ids.include?(essential_role_ids[Itil::RolesConstants::B_TEAM_SUPERVISOR])
        case agent.license_type
        when 'it_agent'
          has_it_sup
        when 'business_agent'
          (has_it_sup || has_biz_sup) && workspace.template_type != Workspace::TEMPLATE_TYPE[:it]
        else
          false
        end
      end
    end
  end
end
