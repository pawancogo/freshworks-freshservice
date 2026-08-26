# frozen_string_literal: true

module ServiceBot
  module Msteams
    class TestingChannelManager
      MS_TEAMS = "ms_teams"
      def initialize(params, testing_group)
        @params = params
        @testing_group = testing_group
      end

      def call
        add_bot_to_parent
        create_channel
        whitelist_channel
        update_testing_group_details
        testing_config_service.set_channel_to_cache(new_channel_id)
        add_users_to_channel(new_channel_id, users_from_params)
        @testing_group
      end

      private

      def testing_config_service
        @testing_config_service ||= ServiceBot::Services::TestingConfigService.new(params: {channel_type: MS_TEAMS})
      end

      def create_channel
        @channel = ServiceBot::Msteams::Collaboration::CreateGroup.new(channel_params).call
        raise StandardError, "Failed to Create Channel" unless channel_created?
      end

      def channel_params
        {
          realm_channel_name: channel_name_from_params,
          realm_team_id: realm_team_id,
          group_parent_id: group_parent_id,
          tool: MS_TEAMS
        }
      end

      def group_parent_id
        @params.dig(:testing_group, :group_parent_id)
      end

      def realm_team_id
        @params.dig(:testing_group, :realm_team_id)
      end

      def channel_name_from_params
        @channel_name_from_params ||= @params.dig(:testing_group, :channel_name)
      end

      def whitelist_channel
        response = ServiceBot::Actions::CreateWhitelistGroups.new(whitelist_params).call
        raise StandardError, "Failed to Whitelist Channel" unless response.success?
      end

      def whitelist_params
        {
          group_ids: [new_channel_id],
          realm: MS_TEAMS
        }
      end

      def channel_created?
        @channel.status.eql?(201)
      end

      def new_channel_id
        @new_channel_id ||= @channel.body.dig('data', 'item', 'id')
      end

      def update_testing_group_details
        [:channel_name, :team_name, :realm_team_id, :group_parent_id].each do |key|
          @testing_group[key] = @params[:testing_group][key]
        end
        @testing_group[:channel_id] = new_channel_id
      end

      def add_bot_to_parent
        ServiceBot::Msteams::Collaboration::AddBotToGroupParent.new(add_bot_params).call
      end

      def add_bot_params
        {
          parent_group_id: realm_team_id,
          tool: MS_TEAMS
        }
      end

      def add_users_to_channel(channel_id, user_ids)
        ServiceBot::Msteams::TestingUserManager.new(channel_id, user_ids).call
      end

      def users_from_params
        @testing_group[:users].presence || @params.dig(:testing_group, :users) || []
      end
    end
  end
end
