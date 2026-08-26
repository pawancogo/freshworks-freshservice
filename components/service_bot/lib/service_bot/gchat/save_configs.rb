# frozen_string_literal: true
module ServiceBot
  module Gchat
    class SaveConfigs
      DEFAULT_INPUTS =
        {
          'notifications' => {
            'ticket_reply' => true,
            'ticket_status_change' => true,
            'sr_approval' => true,
            'change_approval' => true
          }
        }.freeze
      def initialize(params:)
        @account = Account.current
        @channel_id = params['channel_id']
        Rails.logger.info("GChat SaveConfigs: channel_id=#{@channel_id.inspect}")
      end

      def call
        return update_version if app_upgrade?
        # return if direct_call_or_upgrade?
        set_configs
        installed_application.save
        unless direct_call_or_upgrade?
          enable_gen_ai_flags
          expire_keys
        end
      rescue StandardError => e
        Rails.logger.error "GChat SaveConfigs failed: #{e.class} - #{e.message}\n#{e.backtrace&.first(5)&.join("\n")}"
        raise
      end

      def direct_call_or_upgrade?
        return @direct_call if defined?(@direct_call)
        @direct_call ||= ServiceBot::Gchat::InstallationConfigs.states.blank?
      end

      private

      def expire_keys
        ServiceBot::Gchat::InstallationConfigs.expire!
      end

      def update_version
        application = installed_application
        config = application.configs
        config['version'] = ServiceBot.gchat_install_version
        application.configs = config
        application.save!
      end

      def set_configs
        installed_application.configs = DEFAULT_INPUTS.deep_merge(installed_application.configs).deep_merge(updated_configs)
      end

      def updated_configs
        {
          'virtual_agent' => ServiceBot::Gchat::InstallationConfigs.states[:virtual_agent],
          'version' => ServiceBot.gchat_install_version,
          'channel_id' => @channel_id
        }.compact
      end

      def set_va_testing_config
        installed_application.configs = ServiceBot::DefaultVaTestingConfig.new(:gchat, installed_application.configs).call
        installed_application.save!
        testing_config_service.set_activation_reminder
      end

      def testing_config_service
        ServiceBot::Services::TestingConfigService.new(params: {channel_type: 'gchat'})
      end

      def installed_application
        @_current_installed_app ||= (installed_app.presence || new_installed_app)
      end

      def installed_app
        @account.installed_app_data(:service_bot_gchat)
      end

      def new_installed_app
        @account.installed_applications.build(application: application, configs: DEFAULT_INPUTS)
      end

      def application
        @application ||= Integrations::Application.find_by(name: :service_bot_gchat)
      end

      def app_upgrade?
        ServiceBot::Gchat::InstallationConfigs.states[:upgrade_available]
      end

      def enable_gen_ai_flags
        return unless ServiceBot::Gchat::InstallationConfigs.states[:virtual_agent]
        ServiceBot::GenAiConfigs.enable_flags
        ServiceBot::GenAiConfigs.update_freddy_configs(va_summarized: true)
        set_va_testing_config
        Account.current.clear_mee_va_legacy_cx!
      end
    end
  end
end
