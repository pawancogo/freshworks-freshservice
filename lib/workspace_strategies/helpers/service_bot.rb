# frozen_string_literal: true
module WorkspaceStrategies
  module Helpers
    module ServiceBot
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self

      private

      def allowed_keys
        @allowed_keys ||= %i[edit_action workspace_id_mandatory? fallback_workspace_id default_ticket_workspace_id departments_empty? show_only_active? msteams_oauth_url msteams_settings_url workspace_label custom_department_choices? show_workspace? collaborate_configs construct_collab_configs configs_json msteams_current_tenant current_tenant feature_configs_hash multi_msteams_tenant? update_app_settings msteams_input_config].freeze
      end

      def itsm_edit_action(application)
        return 'oauth_redirect_install' if (application.name.in?(%w(service_bot_slack msteams)) && Account.current.virtual_agent_with_esm?) || application.name.in?(%w(msteams))

        'auth_form_install'
      end

      def msp_edit_action(application)
        return 'oauth_redirect_install' if application.name.in?(%w(service_bot_slack msteams))

        'auth_form_install'
      end

      def msp_workspace_id_mandatory?
        ::User.current.agent?
      end

      def itsm_workspace_id_mandatory?
        false
      end

      # It is mandatory for agent to pass a workspace_id, Validation is already taken care in Validation layer
      def msp_fallback_workspace_id
        ::User.current.client&.display_id unless ::User.current.agent?
      end

      def itsm_fallback_workspace_id
        ::Workspace.primary_workspace_display_id
      end

      def msp_default_ticket_workspace_id(_editable_in_portal)
        ::User.current&.client&.display_id
      end

      def itsm_default_ticket_workspace_id(editable_in_portal)
        return nil unless editable_in_portal
        accessible_workspace_ids = ::Workspace.fetch_accessible_workspace_ids
        if accessible_workspace_ids.length == 1
          accessible_workspace_ids.first
        else
          ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
        end
      end

      def msp_departments_empty?
        return ::User.current.departments.empty? if ::User.current.customer?
        workspace = ::Workspace.current
        return workspace.departments.empty? if workspace.present?
        true
      end

      def itsm_departments_empty?
        ::User.current.customer? && ::User.current.departments.empty?
      end

      def msp_show_only_active?
        true
      end

      def itsm_show_only_active?
        ::User.current.customer?
      end

      def msp_workspace_label
        CustomTranslate.by_strategy('js_translations.common.workspace')
      end

      def itsm_workspace_label
        workspace = ::Account.current.ticket_fields_from_cache.detect { |field| field.field_type.eql?('default_workspace') }
        ::User.current.agent? ? workspace.label : workspace.label_in_portal
      end

      def msp_custom_department_choices?(_requester_email)
        true
      end

      def itsm_custom_department_choices?(requester_email)
        ::User.current.customer? && !requester_email.eql?(::User.current.email)
      end

      def itsm_msteams_oauth_url
        "/a/admin/msteams"
      end

      def msp_msteams_oauth_url
        "/ws/#{Client::MSP_CLIENT_DISPLAY_ID}/a/admin/msteams"
      end

      def itsm_msteams_settings_url
        "/a/admin/msteams/settings"
      end

      def msp_msteams_settings_url
        "/ws/#{Client::MSP_CLIENT_DISPLAY_ID}/a/admin/msteams/settings"
      end

      def msp_collaborate_configs(collaboration_config, tenant_id)
        {
          enabled: collaboration_config.dig(:ms_teams, :enabled) && (tenant_id ? collaboration_config.dig(:ms_teams, :tenant_id).eql?(tenant_id) : true),
          allow_channel_creation: collaboration_config.dig(:ms_teams, :allow_channel_creation)
        }
      end

      def itsm_collaborate_configs(collaboration_config, _tenant_id)
        collaboration_config.dig(:ms_teams)
      end

      def msp_construct_collab_configs(tenant_id)
        # .compact is used to remove nil values from the hash constructed
        collaborate_enabled = ::ServiceBot::Msteams::InstallationConfigs.states[:collaborate]
        {ms_teams: { enabled: collaborate_enabled, tenant_id: (tenant_id if collaborate_enabled) }.compact}
      end

      def itsm_construct_collab_configs(_tenant_id)
        {ms_teams: { enabled: ::ServiceBot::Msteams::InstallationConfigs.states[:collaborate] }}
      end

      def msp_configs_json(app_configs)
        app_configs.workspace_configs_json
      end

      def itsm_configs_json(app_configs)
        app_configs.feature_configs_hash
      end

      def msp_msteams_current_tenant(params)
        ::ServiceBot::Msteams::CurrentTenant.new(tenant_id: params[:tenant_id] || params.dig(:client, :channel_unique_id))
      end

      def itsm_msteams_current_tenant(_params)
        Account.current.msteams_app
      end

      def msp_current_tenant(installed_application, params)
        if params[:channel_type] == 'MS_TEAMS'
          ::ServiceBot::Msteams::CurrentTenant.new(tenant_id: params[:tenant_id] || params.dig(:client, :channel_unique_id))
        else
          installed_application
        end
      end

      def itsm_current_tenant(installed_application, _params)
        installed_application
      end

      def msp_feature_configs_hash(_account, feature_configs)
        {
          auth_required: ::ServiceBot::Msteams::CurrentTenant.new.msteams_upgrade_needed?,
          msteams_rsc_supported: ::ServiceBot::Msteams::CurrentTenant.new.msteams_rsc_supported?,
          feature_configs: feature_configs
        }
      end

      def itsm_feature_configs_hash(account, feature_configs)
        {
          auth_required: account.msteams_upgrade_needed?,
          msteams_rsc_supported: account.msteams_rsc_supported?,
          feature_configs: feature_configs
        }
      end

      def msp_multi_msteams_tenant?
        true
      end

      def itsm_multi_msteams_tenant?
        false
      end

      def msp_update_app_settings(current_tenant, filtered_permitted_params)
        current_tenant.configs[:inputs].deep_merge!(filtered_permitted_params.except(:testing_mode, :testing_group))
      end

      def itsm_update_app_settings(current_tenant, filtered_permitted_params)
        current_tenant[:configs][:inputs].deep_merge!(filtered_permitted_params.except(:testing_mode, :testing_group))
      end

      def msp_msteams_input_config
        integrated_resources = Account.current.msteams_app&.integrated_resources
        return {} if integrated_resources.blank?
        integrated_resources.each_with_object({}) do |value, acc|
          acc[:msteams] = value.config_data[:inputs]
        end[:msteams] || {}
      end

      def itsm_msteams_input_config
        Account.current.msteams_app&.configs[:inputs] || {}
      end

      def itsm_show_workspace?
        false
      end

      def msp_show_workspace?
        true
      end
    end
  end
end
