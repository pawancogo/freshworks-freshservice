# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module User
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self
      extend Users::Helper

      MSP_LOCAL_PRIVILEGS = %w[delete_contact manage_contacts assume_contact_identity manage_department delete_department view_locations manage_locations].freeze

      private

      def allowed_keys
        @allowed_keys ||= %i[api_options workspace_mappings agent_accessible_portals requesters_accessible_portal client_params_inclusion user_activation_params user_action_admin_notification_params agent_forgot_admin_subject privilege? account_level_privileges portal email_config_for_user_activation agent_activation_subject_placeholder user_profile_link update_admin_email_domain lookup_name_details agent_group_hash workspace_access update_workspace_privileges permissible_workspace_ids all_accessible_workspaces skip_nil_scope?].freeze
      end

      def msp_workspace_access(user, workspace_id)
        # For MSP, we need to check the workspace access for the user in the global workspace since users in MSP are local to clients.
        return user.workspace_privileges.where(workspace_id: ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).exists? unless ::Account.current.msp_client_acl?
        user.workspace_privileges.exists?(workspace_id: workspace_id) || user.user_roles.exists?(workspace_id: ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      end

      def itsm_workspace_access(user, workspace_id)
        user.workspace_privileges.exists?(workspace_id: workspace_id)
      end

      def itsm_api_options(legacy_msp_enabled, helpdesk_agent)
        if helpdesk_agent
          legacy_msp_enabled ? ::User::USER_API_OPTIONS_LEGACY_MSP : ::User::USER_API_OPTIONS
        else
          legacy_msp_enabled ? ::User::CONTACT_API_OPTIONS_LEGACY_MSP : ::User::CONTACT_API_OPTIONS
        end
      end

      def msp_api_options(_legacy_msp_enabled, helpdesk_agent)
        helpdesk_agent ? ::User::USER_API_OPTIONS_MSP : ::User::CONTACT_API_OPTIONS_MSP
      end

      def msp_workspace_mappings(workspace_privileges:)
        workspace_privileges.exclude_archived_workspace.map(&:workspace_id).reject(&:blank?)
      end

      def itsm_workspace_mappings(workspace_privileges:)
        workspace_privileges.exclude_archived_workspace.each_with_object([]) do |ws_priv, res|
          next if ws_priv.workspace_id == ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
          res << ws_priv.workspace_id
        end.reject(&:blank?)
      end

      def itsm_agent_accessible_portals(account, _user)
        [portal_hash(account.main_portal_from_cache)]
      end

      def msp_agent_accessible_portals(_account, user)
        [portal_hash(user.client&.portal)]
      end

      def itsm_requesters_accessible_portals(account, user)
        return [portal_hash(account.main_portal_from_cache)] unless account.features_included?(:msp_plugin)
        department_ids = user.departments.ids
        Portal.exclude_main_portal
              .where(department_id: department_ids, account_id: account.id)
              .map { |portal| portal_hash(portal) }
      end

      def msp_requesters_accessible_portals(_account, user)
        [portal_hash(user.client&.portal)]
      end

      def portal_hash(portal)
        return {} unless portal
        { host: portal.host, name: portal.name }
      end

      def msp_privilege?(privilege, user, workspace_id)
        options = user.customer? ? { workspace_id: workspace_id } : { account_level_access: true }
        user.privilege?(privilege, nil, options: options)
      end

      def itsm_privilege?(privilege, user, _)
        user.privilege?(privilege, nil, options: {account_level_access: true})
      end

      def msp_account_level_privileges(is_customer = false)
        # For MSP, we need to remove the local privileges from the account level privileges.
        # This change is required since the local privileges can't be verified against the Global workspace since users in MSP are local to clients.
        # Currently, we are handling this only for contacts. It can be extended to Agents later.
        is_customer ? (Helpdesk::Roles::ACCOUNT_LEVEL_PRIV - MSP_LOCAL_PRIVILEGS) : Helpdesk::Roles::ACCOUNT_LEVEL_PRIV
      end

      def itsm_account_level_privileges(_)
        Helpdesk::Roles::ACCOUNT_LEVEL_PRIV
      end

      def msp_client_params_inclusion(user_email)
        client = find_client_based_on_email_domain(user_email)
        { client_name: client&.name, client_id: client&.display_id }
      end

      def itsm_client_params_inclusion(_user_email)
        {}
      end

      def msp_user_activation_params
        {
          agent_template: '<p>Hi {{agent.name_for_email}},<br /><br />Click the URL below to activate your {{service_desk_name}} account:<br /><br />{{activation_url}}<br /><br />If this URL does not work try copying and pasting it in your browser. If you continue to have problems, please feel free to contact us.<br /><br />Regards,<br />{{service_desk_name}}</p>',
          requester_template: '<p>Hi {{contact.name_for_email}},<br /><br />Click the URL below to activate your {{service_desk_name}} account:<br /><br />{{activation_url}}<br /><br />If this URL does not work, try pasting it in your browser. If you continue to have problems, please feel free to contact us.<br /><br />Regards,<br />{{service_desk_name}}</p>',
          requester_subject_template: 'Activate your {{service_desk_name}} account',
          agent_subject_template: 'Activate your {{service_desk_name}} account'
        }
      end

      # Note: This method is not applicable for ESM cloud type accounts.
      # For ESM cloud type accounts, the "P. S. New to Freshservice? Learn how to use the service desk by enrolling in Freshworks Academy" line will not be included in the agent template.
      def itsm_user_activation_params
        {
          agent_template: '<p>Hi {{agent.name_for_email}},<br /><br />Your {{service_desk_name}} account has been created.<br /><br />Click the url below to activate your account!<br /><br />{{activation_url}}<br /><br />If the above URL does not work try copying and pasting it into your browser. If you continue to have problems, please feel free to contact us.<br /><br />P. S. New to Freshservice? Learn how to use the service desk by enrolling in <a href="https://www.freshworks.com/academy/?utm_source=agent-activation&utm_medium=email">Freshworks Academy</a>.<br /><br />Regards,<br />{{service_desk_name}}</p>',
          requester_template: '<p>Hi {{contact.name_for_email}},<br /><br />A new {{service_desk_name}} account has been created for you.<br /><br />Click the url below to activate your account and select a password!<br /><br />{{activation_url}}<br /><br />If the above URL does not work try copying and pasting it into your browser. If you continue to have problems, please feel free to contact us.<br/><br/>Regards,<br/>{{service_desk_name}}</p>',
          requester_subject_template: '{{portal_name}} user activation',
          agent_subject_template: '{{portal_name}} user activation'
        }
      end

      def msp_user_action_admin_notification_params(user, action)
        portal = user.client.portal
        if portal
          portal_url = portal.main_portal? ? portal.account.host : portal.portal_url
          base_options = { portal_name: portal.name, portal_url: portal_url }
        else
          base_options = { portal_name: nil, portal_url: nil }
        end
        return base_options unless action == 'forgot'
        base_options.merge(model_name: user.name, model_email: user.email)
      end

      def itsm_user_action_admin_notification_params(_user, _action)
        {}
      end

      def msp_agent_forgot_admin_subject
        'mailer_notifier.security_notification.agent_delete.subject_for_msp'
      end

      def itsm_agent_forgot_admin_subject
        'mailer_notifier.security_notification.agent_delete.subject'
      end

      def itsm_agent_activation_subject_placeholder
        'portal_name'
      end

      def msp_agent_activation_subject_placeholder
        'service_desk_name'
      end

      def itsm_portal(portal, user)
        portal || ::Portal.current || Account.current.main_portal_from_cache
      end

      def msp_portal(portal, user)
        user ? user.client&.portal : portal
      end

      def msp_email_config_for_user_activation(user, email_config)
        user.client.global_or_local_primary_email_config
      end

      def itsm_email_config_for_user_activation(user, email_config)
        email_config
      end

      def itsm_user_profile_link(_user_id, user_path)
        user_path
      end

      # <a href="/a/clients/1006?current_tab=contacts&amp;selected_item=94086"
      def msp_user_profile_link(user_id, user_path)
        user = ::User.find_by(id: user_id)
        return user_path if user.nil? || (user.client.blank? || user.agent?)
        "/a/clients/#{user.client.display_id}?current_tab=contacts&selected_item=#{user_id}"
      end

      def itsm_update_admin_email_domain(_user); end

      # For an MSP account, this method is called when an user email is updated
      # When the user is an agent and is a play god admin, and the new email domain is different from the previous email domain,
      #   - The new email domain is added to the redis set of admin email domains
      #   - The old email domain is removed from the redis set of admin email domains
      def msp_update_admin_email_domain(user)
        return unless user.agent? && user.play_god_admin? && user.email_previously_changed?

        old_email_domain = user.email_domain(user.email_previously_was)
        new_email_domain = user.email_domain
        return if old_email_domain == new_email_domain

        BaseRedis.sadd(Redis::RedisKeys.key(:admin_email_domains, Account.current.id), new_email_domain)
        SidekiqWorker.enqueue(Agents::EmailDomainUpdateWorker, { account_id: Account.current.id, email_domain: old_email_domain, user_id: user.id })
      end

      def itsm_lookup_name_details(user)
        ::CGI.unescapeHTML(user.name_details)
      end

      def msp_lookup_name_details(user)
        ::Account.current.msp_ws_multi_select? ? user.name : ::CGI.unescapeHTML(user.name_details)
      end

      def itsm_agent_group_hash
        ::Workspace.bound_identifier.groups_from_cache.each_with_object({}) do |group, agent_group_hash|
          agent_group_hash[group.id] = ::CGI.unescapeHTML(group.name)
        end
      end

      def msp_agent_group_hash
        {} # agent group will be an autocomplete fields in MSP use case
      end

      def itsm_update_workspace_privileges(user)
        user.create_global_workspace_privilege
      end

      def msp_update_workspace_privileges(user)
        user.create_global_workspace_privilege
        # For operations like convert to agent from contact, we need to cleanup the non global workspace privileges, since those no longer applicable for agent.
        # When the agent gets roles assigned to specific client, the appropriate privilege entry will be created.
        user.cleanup_workspace_privileges
      end

      def itsm_permissible_workspace_ids(user, _include_global = false)
        user.workspace_ids
      end

      def msp_permissible_workspace_ids(user, include_global = false)
        if Account.current.msp_client_acl?
          return WorkspaceStrategies::Helpers::UserRole.fetch('allowed_workspaces', workspace_id: ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) if user.user_roles.exists?(workspace_id: ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
          include_global ? user.workspace_privileges_from_cache.keys : user.workspace_privileges_from_cache.keys - [::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
        else
          itsm_permissible_workspace_ids(user)
        end
      end

      def msp_all_accessible_workspaces(user)
        # Returns all workspaces if the user has global workspace access or does not have client ACL flag enabled
        # If not, returns only the workspaces that the user has access to except the global workspace
        return ::Workspace.fetch_accessible_workspace_ids if !::Account.current.msp_client_acl? || user.user_roles.exists?(workspace_id: ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        user.workspace_privileges_from_cache.keys - [::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
      end

      def itsm_all_accessible_workspaces(_user)
        ::Workspace.fetch_accessible_workspace_ids
      end

      def msp_skip_nil_scope?(scope)
        Account.current.msp_client_acl? ? scope.blank? : false
      end

      def itsm_skip_nil_scope?(_scope)
        false
      end
    end
  end
end
