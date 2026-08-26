# frozen_string_literal: true
module ServiceBot
  module ExperienceHandler
    module Slack
      class SlackEmojiHelper
        include ServiceBot::ExperienceHandler::Slack::ModalStateHelper
        include ServiceBot::MessageHelper

        def initialize(params:, emoji_name: nil)
          @params = params
          @emoji_name = emoji_name
          @account = Account.current
        end

        def call
          ServiceBot::Actions::PostEmoji.new(payload: emoji_thread_payload).call if post_emoji?
        end

        def emoji_payload
          {
            "act_as": "bot",
            "realm_emoji_identifier": @emoji_name,
            "realm": "slack",
            "realm_channel_id": @params[:slack_channel_id] || slack_channel_id || private_metadata['ext_channel_id'] || private_metadata['external_group_id'] || @params.dig('channel_context', 'external_group_id') || @params.dig('channel_context', 'ext_channel_id'),
            "realm_workspace_id": workspace_id(@params)
          }
        end

        def emoji_thread_payload
          {
            body: emoji_payload,
            thread_id: @params[:parent_thread_id] || parent_message_ts || private_metadata['ts'] || button_action_value['parent_thread_id'] || private_metadata['parent_thread_id'] || @params.dig('channel_context', 'dm_thread_id') || @params.dig('channel_context', 'channel_thread_id'),
          }
        end

        def post_emoji?
          @emoji_name.present? && @account.mee_slack_reactions_write? && va_summarize_enabled? && ServiceBot::Slack::CurrentWorkspace.new(workspace_id: workspace_id(@params)).slack_app_gte?(ServiceBot::SLACK_REACTIONS_WRITE_VERSION)
        end

        def va_summarize_enabled?
          @account.va_summarize_enabled? || @account.chat_ai_agent_studio_enabled?
        end
      end
    end
  end
end
