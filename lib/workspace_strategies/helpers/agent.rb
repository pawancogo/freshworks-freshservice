# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module Agent
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self
      extend Users::Helper
      extend Gamification::GamificationUtil

      private

      def allowed_keys
        @allowed_keys ||= %i[email_domain_validation portal_url_for_export agent_export_subject from_email_for_agent_export admin_notification_additional_params admin_notification_file_name employee_validation workspace_ids_to_map export_agents_additional_params email_config_for_user_activation import_allowed_field? client_by_strategy field_validation_for_client_required workspace_user_attributes reporting_manager_validation admin_notification_subject additional_params_for_agent_create preload_model freddy_copilot_validation gamification_feature_validation workspaces_field_required? redirection_url sole_group_leader_workspace_ids agent_email_domain_validation freshworks_support_mode_validation role_types bound_identifier wf_responder_id_scope agent_visible_workspace_ids duplicate_role_id?].freeze
      end

      def msp_email_domain_validation(user_email)
        find_client_based_on_email_domain(user_email)
      end

      def itsm_email_domain_validation(_user_email)
        true
      end

      def msp_portal_url_for_export(_portal_url, current_user)
        get_portal_url(current_user.client.portal)
      end

      def itsm_portal_url_for_export(portal_url, _current_user)
        portal_url
      end

      def msp_agent_export_subject(options)
        "Export of agents is successful in #{options[:client]&.portal&.name}"
      end

      def itsm_agent_export_subject(options)
        "Agents export for #{options[:domain]}"
      end

      def msp_from_email_for_agent_export
        msp_client = Account.current.msp_client
        email_config = msp_client.primary_email_config ? msp_client.primary_email_config : Account.current.global_workspace_from_cache&.primary_email_config
        email_config&.get_friendly_email
      end

      def itsm_from_email_for_agent_export
        Account.current.default_friendly_email
      end

      def msp_admin_notification_additional_params(user)
        return {} if user.client.blank?
        portal = user.client.portal
        portal_url = get_portal_url(portal)
        { portal_name: portal&.name, portal_url: portal_url, client_name: user.client.name }
      end

      def itsm_admin_notification_additional_params(_user)
        {}
      end

      def get_portal_url(portal)
        return unless portal
        portal.main_portal? ? portal.account.host : portal.portal_url
      end

      def msp_admin_notification_file_name
        'agent_create_msp'
      end

      def itsm_admin_notification_file_name
        'agent_create'
      end

      def msp_employee_validation(_user, _account)
        false
      end

      def itsm_employee_validation(user, account)
        (user.customer? && (account.freshid_v2_restricted_requester? || (account.freshid_phase3_enabled? && (account.msp_enabled? || account.multi_account_msp_enabled?)))) ? false : true
      end

      def msp_workspace_ids_to_map(user, account)
        user_ws_display_ids = user.workspace_users.map(&:workspace_id)
        workspace_ids = account.workspaces.where(display_id: user_ws_display_ids).map(&:id)
        workspace_ids.any? ? workspace_ids.map(&:to_s) : nil
      end

      def itsm_workspace_ids_to_map(_user, _account)
        nil
      end

      def msp_export_agents_additional_params(user)
        { client: user.client }
      end

      def itsm_export_agents_additional_params(_user)
        {}
      end

      def msp_email_config_for_user_activation(_email_config)
        msp_client = Account.current.msp_client
        msp_client.primary_email_config ? msp_client.primary_email_config : Account.current.global_workspace_from_cache&.primary_email_config
      end

      def itsm_email_config_for_user_activation(email_config)
        email_config
      end

      def msp_import_allowed_field?(field_name)
        import_not_allowed_fields_for_msp.exclude?(field_name)
      end

      def itsm_import_allowed_field?(_field_name)
        true
      end

      def import_not_allowed_fields_for_msp
        %w(gamification department_head)
      end

      def msp_client_by_strategy
        Client::MSP_CLIENT_DISPLAY_ID
      end

      def itsm_client_by_strategy
        nil
      end

      def msp_field_validation_for_client_required
        true
      end

      def itsm_field_validation_for_client_required
        false
      end

      def msp_workspace_user_attributes
        { workspace_users_attributes: { workspace_id: Client::MSP_CLIENT_DISPLAY_ID.to_s } }
      end

      def itsm_workspace_user_attributes
        {}
      end

      def msp_reporting_manager_validation(user_id)
        Account.current.msp_client.workspace_users.map(&:user_id).include?(user_id) ? true : false
      end

      def itsm_reporting_manager_validation(user_id)
        Account.current.users.exists?(id: user_id)
      end

      def msp_admin_notification_subject
        'mailer_notifier.security_notification.agent_create.subject_for_msp'
      end

      def itsm_admin_notification_subject
        'mailer_notifier.security_notification.agent_create.subject'
      end

      def msp_additional_params_for_agent_create(workspace_id, from_sanitize)
        workspace_ids = Array(workspace_id.presence || Client::MSP_CLIENT_DISPLAY_ID.to_s)
        return workspace_ids.join(',') if from_sanitize
        { belongs_to_workspace_ids: workspace_ids.first.split(',') }
      end

      def itsm_additional_params_for_agent_create(_workspace_id, _from_sanitize)
        {}
      end

      def itsm_preload_model
        @itsm_agent_preload_model ||= [:user]
      end

      def msp_preload_model
        @msp_agent_preload_model ||= [user: [:member_workspaces]]
      end

      def msp_freddy_copilot_validation(_account)
        false
      end

      def itsm_freddy_copilot_validation(account)
        account.pro_enterprise_migration_addon? || account.freddy_copilot_addon?
      end

      def msp_freshworks_support_mode_validation(_account)
        false
      end

      def itsm_freshworks_support_mode_validation(account)
        account.er_fw_support_mode?
      end

      def msp_gamification_feature_validation(_account)
        false
      end

      def itsm_gamification_feature_validation(account)
        gamification_feature?(account)
      end

      def msp_workspaces_field_required?(_account)
        false
      end

      def itsm_workspaces_field_required?(account)
        account.more_than_one_workspace?
      end

      def msp_redirection_url(user, _path)
        "/a/clients/#{Client::MSP_CLIENT_DISPLAY_ID}?current_tab=contacts&selected_item=#{user.id}"
      end

      def itsm_redirection_url(_user, path)
        path
      end

      def msp_sole_group_leader_workspace_ids(_workspace_ids)
        ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      end

      def itsm_sole_group_leader_workspace_ids(workspace_ids)
        workspace_ids.presence || ::Workspace.primary_workspace_display_id
      end

      def msp_agent_email_domain_validation(agent_emails)
        agent_emails.filter_map do |email|
          client = find_client_based_on_email_domain(email)
          email unless client
        end.compact
      end

      def itsm_agent_email_domain_validation(_agent_emails)
        []
      end

      def msp_role_types
        @msp_role_types ||= [Role::ROLE_TYPES[:data], Role::ROLE_TYPES[:admin]]
      end

      def itsm_role_types
        @itsm_role_types ||= [Role::ROLE_TYPES[:data]]
      end

      # TODO: This can be cleaned up as part of FS-292862
      def itsm_bound_identifier(workspace, _account)
        ::Workspace.bound_identifier(workspace)
      end

      def msp_bound_identifier(workspace, account)
        Account.current.msp_client_acl? ? ::Workspace.bound_identifier(workspace) : account
      end

      def itsm_wf_responder_id_scope
        nil
      end

      def msp_wf_responder_id_scope
        Account.current.msp_client_acl? ? nil : :account
      end

      def msp_duplicate_role_id?(role_ids, role, from_import)
        # MSP allows duplicate role_ids after msp_client_acl flag is turned on, so no validation needed
        Account.current.msp_client_acl? ? (from_import || role_ids.add?(role[:role_id])) : role_ids.add?(role[:role_id])
      end

      def itsm_duplicate_role_id?(role_ids, role, _from_import)
        role_ids.add?(role[:role_id])
      end

      # For ITSM, we hide both global and archived workspaces.
      def itsm_agent_visible_workspace_ids(agent)
        agent.workspaces.visible.map(&:display_id)
      end

      # For MSP, we hide only the archived workspaces.
      def msp_agent_visible_workspace_ids(agent)
        agent.workspaces.all_workspaces.map(&:display_id)
      end
    end
  end
end
