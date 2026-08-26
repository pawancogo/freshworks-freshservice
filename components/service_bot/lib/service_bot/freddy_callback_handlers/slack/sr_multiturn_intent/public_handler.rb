# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Slack
      module SrMultiturnIntent
        class PublicHandler
          include ServiceBot::Message::Slack::AutoTicketCreationMethods
          include ServiceBot::Message::Slack::StreamingMessageHandler
          def initialize(params:)
            @params = params
          end

          def call
            post_multiturn_response
            sync_response_to_ticket(bot: true, reply: message)
          end

          private

          def post_multiturn_response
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
              template_params: { message: message }
            ).channel_payload
          end

          def message
            @params[:responses].first[:message_text].gsub("\n", "\n\n")
          end
        end
      end
    end
  end
end
