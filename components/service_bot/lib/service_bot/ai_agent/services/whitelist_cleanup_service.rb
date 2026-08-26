# frozen_string_literal: true

module ServiceBot
  module AiAgent
    module Services
      # Removes whitelisting for all freshconnect groups associated with a given
      # channel instance (Slack workspace / MS Teams tenant). Invoked when an AI
      # agent is undeployed or deactivated so previously whitelisted channels
      # don't stay tagged to subsequent agents on the same instance.
      #
      # Errors are logged but never raised - whitelist cleanup is best-effort
      # and must not block the higher-level deactivation flow.
      class WhitelistCleanupService
        LOG_TAG = '[AiAgentDeploy][WhitelistCleanup]'

        # Maps mapping.channel (uppercase, as stored on AiAgentChannelMapping)
        # to the freshconnect realm string (lowercase).
        REALM_BY_CHANNEL = {
          'SLACK' => 'slack',
          'MS_TEAMS' => 'ms_teams'
        }.freeze

        def initialize(channel_type:, channel_instance_id:)
          @channel_type = channel_type.to_s
          @channel_instance_id = channel_instance_id
        end

        def call
          return unless supported_channel?
          return if @channel_instance_id.blank?

          ids = whitelisted_group_ids
          return if ids.empty?

          delete_whitelist(ids)
          Rails.logger.info(
            "#{LOG_TAG} cleared whitelisting channel=#{@channel_type} " \
            "instance_id=#{@channel_instance_id} count=#{ids.size}"
          )
        rescue StandardError => e
          Rails.logger.error(
            "#{LOG_TAG} failed channel=#{@channel_type} " \
            "instance_id=#{@channel_instance_id} error=#{e.class}: #{e.message}"
          )
        end

        private

        def supported_channel?
          REALM_BY_CHANNEL.key?(@channel_type)
        end

        def realm
          REALM_BY_CHANNEL[@channel_type]
        end

        def whitelisted_group_ids
          ServiceBot::Actions::WhitelistedGroups.new({
            channel_type: realm,
            workspace_id: @channel_instance_id
          }).group_ids.compact
        end

        def delete_whitelist(group_ids)
          ServiceBot::Actions::DeleteWhitelistGroups.new({
            group_ids: group_ids,
            realm: realm,
            workspace_id: @channel_instance_id
          }).call
        end
      end
    end
  end
end
