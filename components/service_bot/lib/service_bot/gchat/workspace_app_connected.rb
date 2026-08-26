# frozen_string_literal: true

module ServiceBot
  module Gchat
    class WorkspaceAppConnected
      def initialize(input = {})
        @params = input[:params].with_indifferent_access
        @account = Account.current
        (user_from_email || system_user).make_current
      end

      def call
        update_configs
        send_welcome_to_admin
      end

      private

      def installed_app
        @_installed_app ||= @account.installed_app_data(:service_bot_gchat)
      end

      def application
        @_application ||= Integrations::Application.find_by(name: :service_bot_gchat)
      end

      def gchat_app
        installed_app.presence || new_gchat_app
      end

      def send_welcome_to_admin
        admin = user_from_email
        return if admin.blank?

        SidekiqWorker.enqueue(::ServiceBot::ServiceBotNotificationsWorker, {
          config_name: :welcome_message,
          options: { notifier_id: admin.id, workspace_id: space_unique_id },
          channel_type: ::ServiceBot::ChannelConstants::CHANNEL_NAME['GCHAT']
        })
      end

      def update_configs
        app = gchat_app
        app.configs ||= default_configs
        app.configs['channel_id'] ||= numeric_channel_id
        app.configs['space_id'] ||= space_unique_id
        app.configs['version'] = "V#{@params.dig(:client, :app_version)}"
        app.save!
        Rails.logger.info("GChat WorkspaceAppConnected: InstalledApplication saved for account #{@account.id}, channel_id=#{numeric_channel_id}, space_id=#{space_unique_id}")
      end

      def new_gchat_app
        @_new_gchat_app ||= @account.installed_applications.build(application: application, configs: default_configs)
      end

      def default_configs
        {
          'notifications' => {
            'ticket_reply' => true,
            'ticket_status_change' => true,
            'sr_approval' => true,
            'change_approval' => true
          }
        }
      end

      def numeric_channel_id
        @_numeric_channel_id ||= (@params.dig(:client, :channel_id))
      end

      def space_unique_id
        @_space_unique_id ||= @params.dig(:client, :channel_unique_id)
      end

      def email
        @params[:app_users]&.first&.dig(:email)
      end

      def user_from_email
        return if email.blank?

        Account.current.users.find_by(email: email)
      rescue StandardError => error
        Rails.logger.error("GChat WorkspaceAppConnected: Error finding user: #{error}")
        nil
      end

      def system_user
        Account.current.system_user_from_cache
      end
    end
  end
end
