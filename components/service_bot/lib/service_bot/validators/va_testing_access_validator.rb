# frozen_string_literal: true
module ServiceBot
  module Validators
    class VaTestingAccessValidator
      PLATFORMS = %w[SLACK MS_TEAMS GCHAT].freeze
      EVENTS = %w[MESSAGE_RECEIVED APP_MENTION].freeze
      include ServiceBot::EventHandlers::Concerns::ChatAiAgentChannelConcern

      def initialize(params)
        @params = params
        @channel_user = User.current
        @current_account = Account.current
        @workspace_id = workspace_id_param
      end

      def valid?
        skip_validation? || testing_access?
      end

      private

      def skip_validation?
        !restricted_events? || !restricted_platforms? || !testing_mode_enabled?
      end

      def restricted_events?
        @params[:event].in?(EVENTS)
      end

      def restricted_platforms?
        channel_type&.in?(PLATFORMS)
      end

      def testing_mode_enabled?
        testing_config_service.testing_mode_enabled?
      end

      def testing_access?
        if dm_source?
          user_in_testing_group?(@channel_user.id)
        else
          user_in_testing_group?(@channel_user.id) && channel_in_testing_group?(@params[:group_id])
        end
      end

      def dm_source?
        source.eql?('DM') || @params[:group_id].blank?
      end

      def source
        @params.dig(:metadata, :source)
      end

      def workspace_id_param
        @params.dig(:client, :channel_unique_id).presence || @params.dig(:client, :channelUniqueId)
      end

      def channel_type
        @params[:channel_type].presence || @params[:channelType]
      end

      def testing_config_service
        if chat_ai_agent_deployed_in_account_level? && channel_type.to_s.in?(%w[SLACK MS_TEAMS])
          @testing_config_service ||= ServiceBot::AiAgent::Services::TestingConfigService.new(channel_type: channel_type, channel_instance_id: @workspace_id)
        else
          @testing_config_service ||= ServiceBot::Services::TestingConfigService.new(params: {channel_type: channel_type, workspace_id: @workspace_id})
        end
      end

      def user_in_testing_group?(user_id)
        testing_config_service.user_in_testing_group?(user_id)
      end

      def channel_in_testing_group?(channel_id)
        testing_config_service.channel_in_testing_group?(channel_id)
      end
    end
  end
end
