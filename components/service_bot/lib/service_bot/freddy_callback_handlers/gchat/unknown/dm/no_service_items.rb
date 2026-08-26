# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Gchat
      module Unknown
        class Dm
          class NoServiceItems
            include ServiceBot::FreddyCallbackHandlers::Gchat::Common
            include ServiceBot::Message::Gchat::StreamingMessageHandler

            def initialize(params:)
              @params = params
            end

            def call
              conv_summary_from_freddy
              post_cant_find_anything
            end

            private

            def post_cant_find_anything
              post_or_update_message(cant_find_anything_payload)
            end

            def cant_find_anything_payload
              ServiceBot::Actions::MessagePayloadFactory.new(
                context: channel_context,
                template: :cant_find_anything_template_gchat,
                template_params: template_params
              ).dm_payload
            end

            def message
              I18n.t('answer_bot.templates.raise_a_ticket_message')
            end

            def template_params
              template_common_values('DM', feedback_property: 'catalog_items').merge(message: message)
            end
          end
        end
      end
    end
  end
end
