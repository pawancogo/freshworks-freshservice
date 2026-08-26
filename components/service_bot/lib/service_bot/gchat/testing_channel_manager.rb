# frozen_string_literal: true

module ServiceBot
  module Gchat
    class TestingChannelManager
      GCHAT = "gchat"

      def initialize(params, testing_group)
        @params = params
        @testing_group = testing_group
      end

      def call
        create_channel
        update_testing_group_details
        testing_config_service.set_channel_to_cache(new_channel_id)
        add_users_to_channel(new_channel_id, users_from_params)
        @testing_group
      end

      private

      def testing_config_service
        @testing_config_service ||= ServiceBot::Services::TestingConfigService.new(
          params: { channel_type: GCHAT }
        )
      end

      def create_channel
        @channel = ServiceBot::Gchat::Collaboration::CreateGroup.new(channel_params).call
        raise StandardError, "Failed to create GChat test channel" unless channel_created?
      end

      def channel_params
        {
          realm_channel_name: channel_name_from_params,
          tool: GCHAT
        }
      end

      def channel_created?
        @channel&.status&.eql?(201)
      end

      def new_channel_id
        @new_channel_id ||= @channel&.body&.dig('data', 'item', 'id')
      end

      def update_testing_group_details
        @testing_group[:channel_name] = channel_name_from_params
        @testing_group[:channel_id] = new_channel_id
      end

      def channel_name_from_params
        @channel_name_from_params ||= @params.dig(:testing_group, :channel_name)
      end

      def add_users_to_channel(channel_id, user_ids)
        ServiceBot::Gchat::TestingUserManager.new(channel_id, user_ids).call
      end

      def users_from_params
        @testing_group[:users].presence || @params.dig(:testing_group, :users) || []
      end
    end
  end
end
