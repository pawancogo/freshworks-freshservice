# frozen_string_literal: true

module IntegrationServices
  module Services
    module ServiceBot
      class Gchat
        delegate :errors, to: :installed_application

        def initialize(params:)
          @params = (params || {}).with_indifferent_access
          @current_account = Account.current
        end

        def install
          installed_application.save
        end

        private

        def installed_application
          @_installed_application ||= @current_account.installed_applications.build(application: application, configs: default_configs)
        end

        def application
          Integrations::Application.find_by(name: 'service_bot_gchat')
        end

        def default_configs
          {
            'channel_id' => @params[:channel_id],
            'version' => ::ServiceBot.gchat_install_version,
            'notifications' => notification_configs,
            'virtual_agent' => true,
            'space_name' => @params[:name]
          }
        end

        def notification_configs
          { 'ticket_status_change' => true, 'ticket_reply' => true,
            'sr_approval' => true, 'change_approval' => true }
        end
      end
    end
  end
end
