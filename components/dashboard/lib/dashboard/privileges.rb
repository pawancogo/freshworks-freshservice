# frozen_string_literal: true
module Dashboard
  module Privileges
    def check_required_privilege_for_multi_ws(item)
      accessible = item.accessible
      if accessible.visibility == Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents]
        # Visibility of all_agents can only be performed by an IT agent.
        # To edit/delete a dashboard set with all_agents visibility in a multi WS account, it is necessary to have the manage_team_dashboards privilege at the account level.
        current_user.it_agent? && account_level_privilege?
      elsif accessible.visibility == Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:workspace_agents]
        privilege_for_group_or_workspace_agents(accessible.workspace_id)
      elsif accessible.visibility == Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents]
        privilege_for_group_or_workspace_agents(accessible.group.workspace_id)
      else
        current_user.privilege?(:manage_team_dashboards)
      end
    end

    def required_privilege_for_clone?
      current_user.it_agent? ? current_user.privilege?(:manage_team_dashboards) : privilege_in_business_workspace?
    end

    def privilege_for_group_or_workspace_agents(workspace_id)
      return false unless workspace_id
      # Business agent is not allowed to edit or delete the dashboard in the IT workspace, however it is possible to do that within a business workspace.
      return business_workspace?(workspace_id) ? workspace_level_privilege?(workspace_id) : false if current_user.business_agent?
      # In restricted workspace, it is necessary to verify the workspace level privilege as well, even if you have account level privilege.
      return account_level_privilege? && workspace_level_privilege?(workspace_id) if restricted_workspace?(workspace_id)
      return account_level_privilege? || workspace_level_privilege?(workspace_id)
    end

    def business_workspace?(workspace_id)
      Account.current.workspaces.find_by(display_id: workspace_id)&.business_workspace?
    end

    def restricted_workspace?(workspace_id)
      Account.current.workspaces.restricted.where(display_id: workspace_id).exists?
    end

    def account_level_privilege?
      current_user.ws_global_access?(:manage_team_dashboards)
    end

    def workspace_level_privilege?(workspace_id)
      current_user.user_workspace_ids(:manage_team_dashboards).include?(workspace_id)
    end

    def privilege_in_business_workspace?
      current_user.user_workspaces(:manage_team_dashboards).any? { |ws| ws.business_workspace? }
    end
  end
end
