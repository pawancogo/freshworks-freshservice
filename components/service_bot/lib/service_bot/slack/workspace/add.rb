# frozen_string_literal: true
module ServiceBot
  module Slack
    module Workspace
      NOTIFICATION_CONFIGS = {
        ticket_status_change: true,
        ticket_reply: true,
        sr_approval: true,
        change_approval: true
      }

      class Add
        delegate :errors, to: :installed_app

        def initialize(params:)
          @current_account = Account.current
          @params = (params || {}).with_indifferent_access
        end

        def call
          create_workspace
        end

        private

        def create_workspace
          installed_app.integrated_resources.build(integrated_resources)
          installed_app.save
        end

        def integrated_resources
          {
            config_data: config_data,
            local_integratable_id: 1,
            local_integratable_type: 'SLACK',
            remote_integratable_id: @params[:channel_unique_id]
          }
        end

        def config_data
          {
            version: ServiceBot.slack_install_version,
            workspace_name: @params[:name],
            channel_id: @params[:channel_id],
            notifications: NOTIFICATION_CONFIGS,
            virtual_agent: true
          }
        end

        def installed_app
          @_installed_app ||= @current_account.slack_app.presence || new_slack_app
        end

        def new_slack_app
          @_new_slack_app ||= @current_account.installed_applications.build(application: application, configs: {})
        end

        def application
          Integrations::Application.find_by(name: 'service_bot_slack')
        end
      end
    end
  end
end
