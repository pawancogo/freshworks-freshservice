# frozen_string_literal: true

module ServiceBot
  module AiAgent
    class ChannelsConfig
      # Strict API contract: always return all channel types (slack, ms_teams, support_portal).
      # Slack/Msteams use account slack_app/msteams_app and workspace/tenant resources; support_portal uses portals.
      CHANNELS = {
        'SLACK' => Channel::Slack,
        'MS_TEAMS' => Channel::Msteams,
        'support_portal' => Channel::SupportPortal
      }.freeze

      def initialize(account = nil)
        @account = account || Account.current
      end

      def call
        return { channels: [] } if @account.blank?

        result = { channels: channel_handlers.map(&:build_channel) }
        Rails.logger.info("[AiAgentChannelsConfig] GET /channels response: #{result.to_json}")
        result
      end

      def channel_instances(channel_type)
        return { instances: [] } if @account.blank?

        handler = channel_handler_for(channel_type.to_s)
        return { instances: [] } unless handler

        result = { instances: handler.build_instances_detail }
        Rails.logger.info("[AiAgentChannelsConfig] GET /channels/#{channel_type} response: #{result.to_json}")
        result
      end

      private

      def channel_handlers
        return [] if @account.blank?

        @channel_handlers ||= CHANNELS.values.map do |channel_class|
          channel_class.new(@account, channel_mappings_cache, ai_agents_cache)
        end
      end

      def channel_handler_for(channel_type)
        return nil if @account.blank?

        channel_class = CHANNELS[channel_type.upcase] || CHANNELS[channel_type]
        return nil unless channel_class

        channel_class.new(@account, channel_mappings_cache, ai_agents_cache)
      end

      def channel_mappings_cache
        return {} if @account.blank?

        @channel_mappings_cache ||= @account.ai_agent_channel_mappings
                                            .joins(:ai_agent)
                                            .merge(::AiAgent.active)
                                            .group_by { |m| [m.channel, m.channel_instance_id] }
      end

      def ai_agents_cache
        return {} if @account.blank?

        @ai_agents_cache ||= @account.ai_agents.active.index_by(&:id)
      end
    end
  end
end
