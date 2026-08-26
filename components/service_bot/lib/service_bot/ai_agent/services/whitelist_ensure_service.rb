# frozen_string_literal: true

module ServiceBot
  module AiAgent
    module Services
      # Re-whitelists all freshconnect groups associated with an AI agent's
      # channel mapping (launched_channels + testing_group.channels).
      #
      # Why this exists: AiAgentChannelMapping persists the channel selections
      # (launched_channels, testing_group.channels) in our DB, but freshconnect
      # keeps the whitelist in its own store. After flows that purge freshconnect
      # whitelisting (agent deactivation, undeploy, archive/restore), a fresh
      # #deploy must republish those selections to freshconnect or the agent
      # will appear "deployed" with zero scope. CreateWhitelistGroups is
      # idempotent on the freshconnect side (no-op if already whitelisted),
      # which makes this safe to call on every deploy.
      #
      # Errors are logged but never raised - whitelisting is best-effort and
      # must not block #deploy from returning success.
      class WhitelistEnsureService
        LOG_TAG = '[AiAgentDeploy][WhitelistEnsure]'

        # mapping.channel (uppercase) -> freshconnect realm string (lowercase)
        REALM_BY_CHANNEL = {
          'SLACK' => 'slack',
          'MS_TEAMS' => 'ms_teams'
        }.freeze

        def initialize(mapping:)
          @mapping = mapping
          @channel_type = mapping&.channel.to_s
          @channel_instance_id = mapping&.channel_instance_id
        end

        def call
          return unless supported_channel?
          return if @channel_instance_id.blank?

          ids = group_ids_to_whitelist
          return if ids.empty?

          create_whitelist(ids)
          Rails.logger.info(
            "#{LOG_TAG} ensured whitelisting channel=#{@channel_type} " \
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

        # Combines launched_channels and testing_group.channels and extracts
        # freshconnect group ids (the `id` field, not `channel_id` which is the
        # realm id). Items missing an `id` are skipped - they can't be acted on
        # without first installing the bot, which is outside the scope of a
        # re-deploy.
        def group_ids_to_whitelist
          (channel_ids_from(launched_channels) + channel_ids_from(testing_channels)).uniq
        end

        def launched_channels
          Array(@mapping.launched_channels)
        end

        def testing_channels
          testing_group = @mapping.testing_group.presence || {}
          Array(testing_group['channels'] || testing_group[:channels])
        end

        def channel_ids_from(channels)
          channels.filter_map do |channel|
            channel = channel.with_indifferent_access if channel.is_a?(Hash)
            id = channel.is_a?(Hash) ? channel[:id] : nil
            id.to_s if id.present?
          end
        end

        def create_whitelist(group_ids)
          ServiceBot::Actions::CreateWhitelistGroups.new({
            group_ids: group_ids,
            realm: realm,
            workspace_id: @channel_instance_id
          }).call
        end
      end
    end
  end
end
