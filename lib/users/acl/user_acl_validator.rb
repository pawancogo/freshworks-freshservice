# frozen_string_literal: true
module Users
  module Acl
    class UserAclValidator
      attr_accessor :workspace_id, :account_level_access, :restricted_leader_access,
                    :check_for_any_workspace, :object, :privilege_to_validate, :privilege, :user

      def initialize(args)
        self.user = args[:user]
        self.object = args[:object]
        self.privilege = args[:privilege]
        self.account_level_access = args[:account_level_access] || false # global workspace check removed as requesters are belonging to global workspace in ESM mode and even workspace agents needs to access it.
        self.restricted_leader_access = args[:restricted_leader_access] || false
        # We have added check_for_any_workspace to skip the current workspace for side nav for transactional_data as transactional_data is independent of current_workspace.
        self.check_for_any_workspace = args[:check_for_any_workspace] || false
        # Ideally given workspace id should be considered, but we have move workspace cases where we validate against object workspace.
        self.workspace_id = object.try(:workspace_id) || object.try(:workspace)&.display_id || args[:workspace_id]&.to_i || Workspace.current&.display_id
      end

      def user_has_privilege?
        # since the privilege helpdesk_actions is going to be there for all helpdesk agents, so the
        # helpdesk_actions privilege has not been introduced in privileges.yml/roles creation to avoid migrations.
        return user&.agent? if privilege.eql?(:helpdesk_actions)
        return unless valid_privilege?
        return has_privilege_at_workspaces? if unscoped_privilege?
        return check_privilege_in_each_scope # if scoped_privilege?
      end

      def self.call(args)
        Users::Acl::UserAclValidator.new(args).user_has_privilege?
      end

      private

      def valid_privilege?
        return PRIVILEGES.key?(privilege)
      end

      def unscoped_privilege?
        Helpdesk::Roles::UNSCOPED_PRIV.include?(privilege) || (object.nil?)
      end

      # rubocop:disable  Cop/CopDisableFinder, Naming/PredicateName
      def has_privilege_at_workspaces?
        # For all unscoped permissions, we can make use of the cache, as we need not check the key (gl, all_g, spec_g, res) in which the permission is present
        # when only account_level access is needed or the permission check is done for global only modules, we check if user has account level priv and return accordingly
        # when workspace is not passed in param or object does not have workspace, it is enough to check if the user has the specific privilege in any of the workspace - Eg: requesters
        # when privilege is not scoped it is enough to check if the user has the specfic priv either in global/the current_workpsace
        # When object(mostly transactional data) is not present,
        # then it is enough to check if the user has the specfic priv either in global/the current_workpsace(index actions mostly)
        # Added for restricted workspace check
        return restricted_workspace_access?(workspace_id, all_privileged_workspaces, restricted_leader_access) if restricted_workspace?
        return all_privileged_workspaces.include?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) if account_level_access?
        return all_privileged_workspaces.present? if any_workspace?
        return privileged_workspaces.present?
      end
      # rubocop:enable  Cop/CopDisableFinder, Naming/PredicateName

      def restricted_workspace?
        workspace_id.in?(account.restricted_workspace_ids_from_cache)
      end

      def account_level_access?
        account_level_access || WorkspaceStrategies::Helpers::User.fetch('account_level_privileges', user.customer?).include?(privilege.to_s)
      end

      def any_workspace?
        check_for_any_workspace || workspace_id.nil?
      end

      def all_privileged_workspaces
        user.privileged_workspaces_cache(privilege)
      end

      def privileged_workspaces
        (all_privileged_workspaces) & ([workspace_id, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
      end

      # def scoped_privilege?
      #   !unscoped_privilege?
      # end

      def check_privilege_in_each_scope
        has_access = true if global_access?
        if has_access
          has_access = user.ticket_group_access?(object) if object.is_a?(Helpdesk::Ticket)
          return has_access
        end

        return true if has_access || group_access? || restricted_access?
        return false
      end

      def user_privileges
        user.workspace_privileges_from_cache
      end

      def restricted_workspace_access?(workspace_id, all_privileged_workspaces, restricted_leader_access)
        # This case is handled for restricted workspaces and where leader check is present and user who is part of restricted workspace
        present_in_restricted_workspace = all_privileged_workspaces.include?(workspace_id)
        return present_in_restricted_workspace unless restricted_leader_access
        present_in_restricted_workspace && user.workspace_privileges.where(workspace_id: workspace_id).first.try(:leader)
      end

      def restricted_lvl_access? # test this when restricted_lvl_access? return false and what returns if ws is not restricted cases
        @restricted_lvl_access ||= if restricted_workspace?
          restricted_workspace_access?(workspace_id, user_privileges, restricted_leader_access)
        else
          true
        end
      end

      # rubocop:disable Cop/CopDisableFinder, Naming/PredicateName
      def has_access?(user_priv, privilege) # move this to helper/ util
        !(user_priv.to_i & 2**PRIVILEGES[privilege]).zero?
      end
      # rubocop:enable Cop/CopDisableFinder, Naming/PredicateName

      # In ITSM mode, fetch workspace privilege using the workspace being validated
      # In MSP mode, when msp_client_acl is enabled,
      #   when workspace_id is global workspace, fetch workspace privilege using global workspace
      #   when workspace_id is not global workspace, fetch union of passed workspace and global workspace
      # when msp_client_acl is disabled, fetch workspace privilege using global workspace
      def user_priv_in_workspace
        WorkspaceStrategies::Helpers::UserRole.fetch('privileges', user_privileges: user_privileges, workspace_id: workspace_id)
      end

      def global_access?
        restricted_lvl_access? && (user_priv_in_workspace.present? && has_access?(user_priv_in_workspace[:gl], privilege))
      end

      def group_access?
        #   return false unless self[:helpdesk_agent]
        return false unless restricted_lvl_access?
        has_priv = user_priv_in_workspace.present? && (has_access?(user_priv_in_workspace[:all_g], privilege) || has_access?(user_priv_in_workspace[:spec_g], privilege))
        return has_priv unless has_priv && object.present? && defined?(object.responder_id)
        return check_object_group(has_priv)
      end

      def check_object_group(has_priv)
        has_access = false
        if object.is_a?(Solution::Article)
          return has_priv unless object.folder.managing_group_folder
          has_access = (object.responder_id == user.id || ( user.privileged_groups(privilege, user_priv_in_workspace, object.workspace_id) & group_id_arr(object)).present?)
        else
          has_access = (object.responder_id == user.id || ( user.privileged_groups(privilege, user_priv_in_workspace, object.workspace_id) & group_id_arr(object)).present?)
        end
        return has_access
      end

      def restricted_access?
        #   return false unless self[:helpdesk_agent]
        return false unless restricted_lvl_access?
        has_priv = user_priv_in_workspace.present? && has_access?(user_priv_in_workspace[:res], privilege)
        return has_priv if object.nil? || !defined?(object.responder_id)
        return has_priv && object.responder_id == user.id
      end

      def group_id_arr(object)
        object.is_a?(Solution::Article) ? object.folder.manage_by_group_ids : [object.group_id]
      end

      def account
        Account.current
      end
    end
  end
end
