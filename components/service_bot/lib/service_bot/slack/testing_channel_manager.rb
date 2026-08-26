# frozen_string_literal: true

module ServiceBot
  module Slack
    class TestingChannelManager
      SLACK = "slack"
      include ServiceBot::AiAgent::Errors::ChannelErrorHandler

      def initialize(params, testing_group, workspace_id)
        @params = params
        @testing_group = testing_group
        @workspace_id = workspace_id
      end

      def call
        create_channel
        whitelist_channel
        update_testing_group_details
        testing_config_service.set_channel_to_cache(new_channel_id)
        add_users_to_slack(new_channel_id, users_from_params)
        @testing_group
      end

      private

      def testing_config_service
        @testing_config_service ||= ServiceBot::Services::TestingConfigService.new(params: { channel_type: SLACK, workspace_id: @workspace_id })
      end

      def create_channel
        @channel = ServiceBot::Slack::Collaboration::CreateGroupWithUsers.new(channel_params).call
        handle_channel_creation_errors(@channel, platform: :slack) unless channel_created?
      end

      def channel_params
        {
          tool: SLACK,
          realm_channel_name: channel_name_from_params,
          realm_workspace_id: @workspace_id
        }
      end

      def whitelist_channel
        response = ServiceBot::Actions::CreateWhitelistGroups.new(whitelist_params).call
        raise ServiceBot::AiAgent::Errors::CustomError.new('Failed to whitelist testing channel', 'WHITELIST_FAILED', :unprocessable_entity) unless response.success?

        notify_channel
      end

      def whitelist_params
        {
          realm: SLACK,
          group_ids: [new_channel_id],
          workspace_id: @workspace_id
        }.compact
      end

      def notify_channel
        ServiceBot::Slack::WhitelistNotificationService.new(group_ids: [new_channel_id]).notify
      end

      def channel_created?
        @channel.status.eql?(201)
      end

      def new_channel_id
        @new_channel_id ||= @channel.body.dig('data', 'item', 'id')
      end

      def update_testing_group_details
        @testing_group[:channel_name] = channel_name_from_params
        @testing_group[:channel_id] = new_channel_id
      end

      def channel_name_from_params
        @channel_name_from_params ||= @params.dig(:testing_group, :channel_name)
      end

      def add_users_to_slack(channel_id, user_ids)
        ServiceBot::Slack::TestingUserManager.new(channel_id, user_ids, @workspace_id).call
      end

      def users_from_params
        @testing_group[:users].presence || @params.dig(:testing_group, :users) || []
      end
    end
  end
end
