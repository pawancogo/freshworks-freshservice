
# frozen_string_literal: true
module ServiceBot
  module Msteams
    module Tenant
      # Creates a new MS Teams tenant (IntegratedResource) in multi-tenancy mode
      class Add
        # Default notification settings for new MS Teams tenants
        NOTIFICATION_INPUTS = {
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
        delegate :errors, to: :installed_app

        def initialize(params:)
          @current_account = Account.current
          @params = (params || {}).with_indifferent_access
        end

        # Creates a new tenant (IntegratedResource) and associates it with InstalledApplication
        def call
          create_tenant
        end

        private

        # Builds and saves a new IntegratedResource for this MS Teams tenant
        def create_tenant
          installed_app.integrated_resources.build(integrated_resources_params)
          installed_app.save
        end

        # Returns parameters for creating the IntegratedResource record
        def integrated_resources_params
          {
            config_data: config_data,
            local_integratable_id: 1,
            local_integratable_type: 'MSTEAMS',
            remote_integratable_id: @params[:channel_unique_id] || @params['client']['channel_unique_id']
          }
        end

        # Returns the default configuration for a new tenant
        def config_data
          {
            inputs: NOTIFICATION_INPUTS.merge(
              'version' => ServiceBot.ms_teams_install_version,
              'ml_suggestions' => ServiceBot::Msteams::InstallationConfigs.states[:virtual_agent]
            )
          }
        end

        # Returns existing MS Teams InstalledApplication or creates a new one
        def installed_app
          @_installed_app ||= @current_account.msteams_app.presence || new_msteams_app
        end

        def new_msteams_app
          @_new_msteams_app ||= @current_account.installed_applications.build(application: application, configs: {})
        end

        def application
          Integrations::Application.find_by(name: 'msteams')
        end
      end
    end
  end
end
