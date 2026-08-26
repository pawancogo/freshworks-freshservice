# frozen_string_literal: true

module ServiceBot
  module VaTestingConfiguration
    class Msteams
      include ServiceBot::VaTestingConfigHelper

      def initialize(platform, config, params = {})
        @platform = platform.to_s
        @original_config = config.with_indifferent_access
        @config = @original_config[:inputs] ||= {} # Helper works with inputs section
        @params = params || {}
        @testing_group = initial_testing_group_data
        @workspace_id = @params[:workspace_id] || @params[:tenant_id]
      end

      def call
        return @original_config unless testing_mode_enabled?
        if testing_mode_disabled_in_params?
          disable_testing_mode
          return @original_config
        end
        update_testing_group
        @original_config
      end

      def update_testing_group
        update_users
        update_channel_config
        send_notifications if notify_users?
        update_testing_group_in_config
      end

      def testing_channel_manager
        @testing_channel_manager ||= ServiceBot::Msteams::TestingChannelManager.new(
          @params, @testing_group
        )
      end
    end
  end
end
