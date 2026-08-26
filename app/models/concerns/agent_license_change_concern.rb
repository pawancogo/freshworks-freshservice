# frozen_string_literal: true
module AgentLicenseChangeConcern
    extend ActiveSupport::Concern

    included do
      after_commit :process_license_changes
    end

    def process_license_changes
      return unless previous_changes.key?(:license_type)

      remove_account_wide_roles if license_changed_to_business?
      workspace_privileges.includes(:workspace).find_each do |ws_privilege|
        license_changed_to_it? ? process_license_change_to_it(ws_privilege) : process_license_change_to_business(ws_privilege)
        ws_privilege.populate_privileges_and_scopes
        ws_privilege.save
      end
    end

    # Checks if the agent license changed from business to it
    def license_changed_to_it?
      previous_changes.dig(:license_type, 0)&.to_sym == Agent::LICENSE_TYPE_REVERSE_MAPPING['business'] &&
        license_type.to_sym == Agent::LICENSE_TYPE_REVERSE_MAPPING['it']
    end

    def license_changed_to_business?
      previous_changes.key?(:license_type) && !license_changed_to_it?
    end

    private

    def remove_account_wide_roles
      global_ws_id = Account.current.global_workspace_from_cache&.display_id
      return unless global_ws_id

      account_wide_roles = user.user_roles.where(workspace_id: global_ws_id)
      account_wide_roles.map(&:destroy)
    end

    # Handles workspace manager & role changes for an agent during license update
    # @param [WorkspacePrivilege] ws_privilege
    def process_license_change_to_it(ws_privilege)
      return unless ws_privilege.manager?

      Rails.logger.info("Handling license_type change for ws_privilege #{ws_privilege.inspect}")
      restricted_ws = ws_privilege.workspace.restricted?
      only_leader_in_restricted_ws = restricted_ws && sole_manager_in_workspace?(ws_privilege.workspace_id, use_preloaded_cache: true)
      if only_leader_in_restricted_ws
        ws_privilege.convert_business_to_it_supervisor if ws_privilege.it_supervisor_role.blank?
      else
        demote_ws_manager(ws_privilege)
      end
    end

    def process_license_change_to_business(ws_privilege)
      return if ws_privilege.restricted_ws_sole_manager? || ws_privilege.workspace.business_workspace? ||
        ws_privilege.workspace.global_workspace?

      ws_privilege.revoke_ws_admin_role
      demote_ws_manager(ws_privilege)
    end
end
