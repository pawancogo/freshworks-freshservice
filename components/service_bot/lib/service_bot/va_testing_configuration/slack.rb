# frozen_string_literal: true

module ServiceBot
  module VaTestingConfiguration
    class Slack
      include ServiceBot::VaTestingConfigHelper

      def initialize(platform, config, params = {})
        @platform = platform.to_s
        @config = config.with_indifferent_access # Slack uses config directly
        @params = params || {}
        @testing_group = initial_testing_group_data
        @workspace_id = @params[:workspace_id]
      end

      def call
        return @config unless testing_mode_enabled?
        if testing_mode_disabled_in_params?
          disable_testing_mode
          return @config
        end
        update_testing_group
        @config
      end

      def update_testing_group
        config_update_users
        update_channel_config
        send_notifications if notify_users?
        update_testing_group_in_config
      end

      def config_update_users
        return if users_from_params.empty?
        update_users
        testing_user_manager.call
      end

      def testing_user_manager
        @testing_user_manager ||= ServiceBot::Slack::TestingUserManager.new(@testing_group[:channel_id], new_users, @workspace_id)
      end

      def testing_channel_manager
        @testing_channel_manager ||= ServiceBot::Slack::TestingChannelManager.new(
          @params, @testing_group, @workspace_id
        )
      end
    end
  end
end
