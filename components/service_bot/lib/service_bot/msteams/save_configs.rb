# frozen_string_literal: true
module ServiceBot
  module Msteams
    class SaveConfigs
      DEFAULT_INPUTS = {
        inputs: {
          'msteams_setup_completed' => true,
          'agent_updated' => true,
          'reply_added' => true,
          'note_added' => true,
          'status_or_priority_changed' => true,
          'group_updated' => true,
          'service_request' => true,
          'agent_change_approval' => true,
          'requester_ticket_reply_added' => true,
          'requester_ticket_resolved' => true,
          'requester_service_request_approval' => true,
          'requester_change_approval' => true,
          'ml_suggestions' => true
        }
      }

      def initialize(params:)
        @account = Account.current
        @params = params
        @tenant_id = @params['channel_unique_id']
      end

      def call
        return if app_upgrade?
        set_configs
        save_collaborate_config
        update_gen_ai_configs
      end

      private

      # MSP: msteams save configs to integrated_resources
      # ITSM: msteams save configs to installed_application
      def set_configs
        if WorkspaceStrategies::Helpers::ServiceBot.fetch(:multi_msteams_tenant?)
          integrated_resource.configs = integrated_resource.configs.deep_merge(integrated_configs).with_indifferent_access
          integrated_resource.save!
        else
          installed_application.configs = DEFAULT_INPUTS.deep_merge(installed_application.configs).deep_merge(updated_configs)
          installed_application.save
        end
      end

      def integrated_resource
        @_integrated_resource ||= begin
          create_tenant unless integrated_resource_exists?
          ServiceBot::Msteams::TenantResource.new(tenant_id: @tenant_id)
        end
      end

      def integrated_resource_exists?
        Account.current.installed_applications.includes(:application).index_by { |v| v.application.name.to_sym }[:msteams]&.integrated_resources&.find_by(remote_integratable_id: @tenant_id).present?
      end

      def create_tenant
        ServiceBot::Msteams::Tenant::Add.new(params: @params).call
      end

      def integrated_configs
        {
          inputs: DEFAULT_INPUTS[:inputs].transform_keys(&:to_sym)
        }
      end

      def save_collaborate_config
        construct_collab_configs = WorkspaceStrategies::Helpers::ServiceBot.fetch(:construct_collab_configs, @tenant_id)
        collaboration_config.config = collaboration_config.config.deep_merge(construct_collab_configs)
        collaboration_config.save
      end

      def collaboration_config
        @_collaboration_config ||= Config.collaboration
      end

      def updated_configs
        {
          inputs: {
            'ml_suggestions' => ServiceBot::Msteams::InstallationConfigs.states[:virtual_agent],
            'version' => ServiceBot.ms_teams_install_version
          }
        }
      end

      def installed_application
        @_current_installed_app ||= (installed_app.presence || new_installed_app)
      end

      def installed_app
        @account.installed_app_data(:msteams)
      end

      def new_installed_app
        @account.installed_applications.build(application: application, configs: DEFAULT_INPUTS)
      end

      def set_va_testing_config
        installed_application.configs = ServiceBot::DefaultVaTestingConfig.new(:ms_teams, installed_application.configs).call
        installed_application.save!
        testing_config_service.set_activation_reminder
      end

      def testing_config_service
        ServiceBot::Services::TestingConfigService.new(params: {channel_type: 'ms_teams'})
      end

      def application
        @application ||= Integrations::Application.find_by(name: :msteams)
      end

      def app_upgrade?
        ServiceBot::Msteams::InstallationConfigs.states[:app_upgrade]
      end

      def update_gen_ai_configs
        return unless ServiceBot::Msteams::InstallationConfigs.states[:virtual_agent]
        ServiceBot::GenAiConfigs.enable_flags
        ServiceBot::GenAiConfigs.update_freddy_configs(va_summarized: true)
        set_va_testing_config
        Account.current.clear_mee_va_legacy_cx!
      end
    end
  end
end
