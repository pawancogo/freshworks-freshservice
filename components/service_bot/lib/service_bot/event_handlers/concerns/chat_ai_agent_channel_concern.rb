# frozen_string_literal: true

module ServiceBot
  module EventHandlers
    module Concerns
      module ChatAiAgentChannelConcern
        extend ActiveSupport::Concern

        def channel_type_param
          return nil unless instance_variable_defined?(:@params) && @params

          @params[:channel_type].presence ||
            @params[:channelType].presence ||
            @params.dig(:action_block, :channel_type).presence ||
            @params.dig(:metadata, :channel_context, :channel_type).presence
        end

        def active_agent_channel_mapping_exists_for_account_level?
          ::AiAgentChannelMapping.active_mapping_exists_for_account_channel?(
            Account.current.id,
            channel_type_param
          )
        end

        def chat_ai_agent_deployed_in_account_level?
          @_chat_ai_agent_deployed_in_current_channel ||= (
            Account.current.chat_ai_agent_studio_enabled? && active_agent_channel_mapping_exists_for_account_level?
          )
        end
      end
    end
  end
end
