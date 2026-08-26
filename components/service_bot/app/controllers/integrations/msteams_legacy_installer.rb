# frozen_string_literal: true
module Integrations
  class MsteamsLegacyInstaller
    APP_NAME = Integrations::Constants::APP_NAMES[:msteams]
    DEFAULT_INPUTS = {
      inputs: {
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
        'ml_suggestions' => true,
        'msteams_setup_completed' => true,
        'mandate_business_rules' => false
       }
    }

    def initialize(account, user_id, config_params)
      @account = account.make_current
      @user = account.users.find(user_id).make_current
      @config_params = config_params
    end

    def install
      new_installed_app
      msteams_installation_handler.call
    end

    private

    def new_installed_app
      @installed_app ||= @account.installed_applications.build(application: application, configs: get_config_params)
    end

    def get_config_params
      DEFAULT_INPUTS[:inputs].merge!(@config_params)
      DEFAULT_INPUTS
    end

    def application
      @application ||= Integrations::Application.find_by(name: APP_NAME)
    end

    def msteams_installation_handler
      @_msteams_installation_handler ||= IntegrationServices::Services::ServiceBot::MsteamsInstallationHandler.new(installed_application: new_installed_app)
    end
  end
end
