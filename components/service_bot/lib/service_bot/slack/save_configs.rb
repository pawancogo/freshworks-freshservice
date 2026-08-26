# frozen_string_literal: true
module ServiceBot
  module Slack
    class SaveConfigs
      DEFAULT_INPUTS =
        {
          'notifications' => {
            'ticket_reply' => true,
            'ticket_status_change' => true,
            'sr_approval' => true,
            'change_approval' => true
          }
        }
      def initialize(params:)
        @account = Account.current
        @workspace_id = params['channel_unique_id']
      end

      def call
        return update_version if app_upgrade?
        return if direct_call_or_upgrade?
        set_configs
        save_collaborate_config if single_workspace?
        installed_application.save
        enable_gen_ai_flags
        expire_keys
      end

      def direct_call_or_upgrade?
        return @direct_call if defined?(@direct_call)
        @direct_call ||= ServiceBot::Slack::InstallationConfigs.states.blank?
      end

      private

      def expire_keys
        ServiceBot::Slack::InstallationConfigs.expire!
      end

      def update_version
        current_workspace = ServiceBot::Slack::CurrentWorkspace.new(workspace_id: @workspace_id)
        # since  current_workspace.configs and current_workspace.configs= reference to the different object  setting current_workspace.configs[:version]= version is not working.
        config = current_workspace.configs
        config[:version] = ServiceBot.slack_install_version
        current_workspace.configs = config
        current_workspace.save!
      end

      def set_configs
        # Fix: Apply .with_indifferent_access to prevent duplicate notification keys.
        # this working for itsm, because with_indifferent_access is applied in set_va_testing_config method which called only if virtual_agent is true.
        # for msp, virtual_agent is false. hence, its set as symbol hash instead of string hash.
        integrated_resource.configs = integrated_resource.configs.deep_merge(integrated_configs).with_indifferent_access
        integrated_resource.save!
      end

      def integrated_configs
        {
          notifications: DEFAULT_INPUTS['notifications'].transform_keys(&:to_sym),
          virtual_agent: ServiceBot::Slack::InstallationConfigs.states[:virtual_agent]
        }
      end

      def save_collaborate_config
        if collaboration_config
          collaboration_config.config = collaboration_config.config.deep_merge(collaborate_slack_config)
          collaboration_config.save!
        else
          Config.collaboration = { slack: { enabled: ServiceBot::Slack::InstallationConfigs.states[:collaborate] } }
        end
      end

      def collaborate_slack_config
        {
          slack: {
            enabled: collaborate_slack_installation_configs,
            workspace_id: colloborate_workspace_id
          }.compact
        }
      end

      def colloborate_workspace_id
        @workspace_id if collaborate_slack_installation_configs
      end

      def collaborate_slack_installation_configs
        ServiceBot::Slack::InstallationConfigs.states[:collaborate]
      end

      def collaboration_config
        @_collaboration_config ||= Config.collaboration
      end

      def updated_configs
        {
            'virtual_agent' => ServiceBot::Slack::InstallationConfigs.states[:virtual_agent]
        }
      end

      def set_va_testing_config
        current_workspace = integrated_resource
        current_workspace.configs = ServiceBot::DefaultVaTestingConfig.new(:slack, current_workspace.configs).call
        current_workspace.save!
        testing_config_service.set_activation_reminder
      end

      def testing_config_service
        ServiceBot::Services::TestingConfigService.new(params: {channel_type: 'slack', workspace_id: @workspace_id})
      end

      def installed_application
        @_current_installed_app ||= (installed_app.presence || new_installed_app)
      end

      def integrated_resource
        @_integrated_resource ||= ServiceBot::Slack::WorkspaceResource.new(workspace_id: @workspace_id)
      end

      def installed_app
        @account.installed_app_data(:service_bot_slack)
      end

      def new_installed_app
        @account.installed_applications.build(application: application, configs: DEFAULT_INPUTS[:configs])
      end

      def application
        @application ||= Integrations::Application.find_by(name: :service_bot_slack)
      end

      def app_upgrade?
        ServiceBot::Slack::InstallationConfigs.states[:upgrade_available]
      end

      def enable_gen_ai_flags
        return unless ServiceBot::Slack::InstallationConfigs.states[:virtual_agent]
        ServiceBot::GenAiConfigs.enable_flags
        ServiceBot::GenAiConfigs.update_freddy_configs(va_summarized: true)
        set_va_testing_config
        Account.current.clear_mee_va_legacy_cx!
      end

      def single_workspace?
        @account.slack_app.integrated_resources.one?
      end
    end
  end
end
