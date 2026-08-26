# frozen_string_literal: true

module ServiceBot
  module EventHandlers
    class WorkspaceAppDisconnected
      SERVICE_BOT_APPS =
        { SLACK: :service_bot_slack,
          MS_TEAMS: :msteams,
          GCHAT: :service_bot_gchat
        }.with_indifferent_access

      def initialize(input = {})
        @params = input[:params]
        @application = input[:application]
        @account = Account.current
        @channel_id = @params.dig(:client, :channel_id).to_i
        @workspace_id = @params.dig(:client, :channel_unique_id)
      end

      def call
        case channel_type
        when 'SLACK'
          capture_slack_workspace_name_for_cache
          delete_slack_integration
        when 'MS_TEAMS'
          delete_existing_group_channel_mapping
        when 'GCHAT'
          delete_gchat_integration
        end
        clear_redis_entry
      end

      private

      def clear_redis_entry
        BaseRedis.remove_key(Redis::RedisKeys::SERVICEBOT_CHANNEL_DELETED % { channel_type: SERVICE_BOT_APPS[channel_type], account_id: @account.id })
        clear_va_testing_cache if ms_teams? || gchat? || slack?
      end

      def channel_type
        @params[:channel_type]
      end

      def capture_slack_workspace_name_for_cache
        configs = ServiceBot::Slack::CurrentWorkspace.new(workspace_id: @workspace_id).configs
        @slack_workspace_name = configs.dig(:workspace_name).presence || configs.dig('workspace_name').presence || 'default'
      rescue StandardError
        @slack_workspace_name = 'default'
      end

      def clear_va_testing_cache
        platform, ws_name = va_testing_cache_key_params
        return if platform.blank?

        BaseRedis.del(Redis::RedisKeys::VA_TEST_CHANNEL % { account_id: @account.id, platform: platform, ws_name: ws_name })
        BaseRedis.del(Redis::RedisKeys::VA_TEST_USERS % { account_id: @account.id, platform: platform, ws_name: ws_name })
      end

      def va_testing_cache_key_params
        if ms_teams?
          %w[ms_teams default]
        elsif gchat?
          %w[gchat default]
        elsif slack?
          ['slack', @slack_workspace_name.to_s.presence || 'default']
        else
          [nil, nil]
        end
      end

      def delete_existing_group_channel_mapping
        @account.servicebot_mappings.msteams.destroy_all
        ServiceBot::AiAgent::Services::ChannelMappingCleanupService.new(
          channel_type: :MS_TEAMS
        ).call
      end

      def delete_gchat_integration
        installed_application&.destroy
      end

      def installed_application
        @_installed_application ||= @account.installed_app_data(SERVICE_BOT_APPS[channel_type])
      end

      def delete_slack_integration
        delete_workspace
      end

      def delete_workspace
        ServiceBot::Slack::Workspace::Remove.new(params: {channel_id: @channel_id, workspace_id: @workspace_id}).call
      end

      def ms_teams?
        channel_type.eql?('MS_TEAMS')
      end

      def gchat?
        channel_type.eql?('GCHAT')
      end

      def slack?
        channel_type.eql?('SLACK')
      end
    end
  end
end
