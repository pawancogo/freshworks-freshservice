# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Gchat
      module ServiceItems
        class PrivateHandler
          include ServiceBot::FreddyCallbackHandlers::Gchat::ServiceItems::Payload
          include ServiceBot::Message::Gchat::StreamingMessageHandler

          def initialize(items:, params:)
            @items = items
            @params = params
          end

          def call
            ask_user_to_check_dm_in_channel
            post_item_suggestions_to_dm
          end

          private

          def ask_user_to_check_dm_in_channel
            return if dm_scope?
            post_check_dm_message_in_channel
          end

          def post_check_dm_message_in_channel
            ServiceBot::Actions::PostMessage.new(payload: ask_user_to_check_dm_payload).call
          end

          def ask_user_to_check_dm_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: @params[:channel_context],
              template: :gchat_simple_message,
              template_params: {
                message: check_dm_message
              }
            ).channel_payload
          end

          def post_item_suggestions_to_dm
            post_or_update_message(post_item_suggestions_payload)
          end

          def post_item_suggestions_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context,
              template: :gchat_service_item_suggestions_in_dm,
              template_params: template_params('DM').merge(template_values)
            ).dm_payload
          end

          def check_dm_message
            I18n.t('integrations.service_bot.gchat.service_item_private_message')
          end

          def public?
            false
          end
        end
      end
    end
  end
end
