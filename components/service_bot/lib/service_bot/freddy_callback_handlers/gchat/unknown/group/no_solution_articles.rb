# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Gchat
      module Unknown
        class Group
          class NoSolutionArticles
            include ServiceBot::FreddyCallbackHandlers::Gchat::Common
            include ServiceBot::Message::Gchat::StreamingMessageHandler

            def initialize(params:)
              @params = params
            end

            def call
              conv_summary_from_freddy
              post_cant_find_anything_in_channel
            end

            private

            def post_cant_find_anything_in_channel
              post_or_update_message(cant_find_anything_payload)
            end

            def cant_find_anything_payload
              ServiceBot::Actions::MessagePayloadFactory.new(
                context: channel_context,
                template: :cant_find_anything_template_gchat,
                template_params: template_common_values('GROUP').merge(message: I18n.t('answer_bot.templates.raise_a_ticket_message'))
              ).channel_payload
            end
          end
        end
      end
    end
  end
end
