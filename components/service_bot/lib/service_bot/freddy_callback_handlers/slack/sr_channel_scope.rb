# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Slack
      class SrChannelScope
        include ServiceBot::Message::Slack::StreamingMessageHandler
        def initialize(params:)
          @params = params
          @account = Account.current
        end

        def call
          return unless group_scope?
          post_ask_user_to_check_dm
        end

        private

        def group_scope?
          (@account.conversational_support_in_slack_channel? || @account.chat_ai_agent_studio_enabled?) && @params.dig(:channel_context, :scope).eql?('GROUP')
        end

        def post_ask_user_to_check_dm
          if Account.current.slack_group_streaming?
            post_or_update_message(payload)
          else
            ServiceBot::Actions::PostMessage.new(payload: payload).call
          end
        end

        def payload
          ServiceBot::Actions::MessagePayloadFactory.new(
            context: Account.current.slack_group_streaming? ? channel_context : @params[:channel_context],
            template: :simple_message,
            template_params: {
              message: I18n.t('answer_bot.templates.conversational_sr_dm_message')
            }
          ).channel_payload
        end
      end
    end
  end
end
