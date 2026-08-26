# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Gchat
      module ServiceItems
        class PublicHandler
          include ServiceBot::FreddyCallbackHandlers::Gchat::ServiceItems::Payload
          include ServiceBot::Message::Gchat::StreamingMessageHandler

          def initialize(items:, params:)
            @items = items
            @params = params
          end

          def call
            post_item_suggestions_in_channel
          end

          private

          def post_item_suggestions_in_channel
            post_or_update_message(post_item_suggestions_payload)
          end

          def post_item_suggestions_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context,
              template: :gchat_service_items_in_channel,
              template_params: template_params('GROUP').merge(template_values)
            ).channel_payload
          end

          def public?
            true
          end
        end
      end
    end
  end
end
