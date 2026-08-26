# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Msteams
      module CreateServiceRequest
        class ConfirmationMessagePublicHandler
          def initialize(params:)
            @params = params
          end

          def call
            post_ticket_create_message_in_channel
            notify_user
          end

          private

          def notify_user
            ServiceBot::Msteams::SrCreatedMessage.new(params: @params.merge(show_ai_disclaimer: true)).call
          end

          def post_ticket_create_message_in_channel
            ServiceBot::Actions::PostMessage.new(payload: check_in_channel_payload).call
          end

          def check_in_channel_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: @params[:channel_context],
              template: :simple_message_msteams,
              template_params: { message: message, weight: 'Default' }
            ).teams_channel_payload
          end

          def message
            I18n.t("answer_bot.ticket_confirmation", ticket_url: ticket_details.dig(:ticket_link), subject: ticket_details.dig(:subject).truncate(25), human_display_id: ticket_details[:human_display_id])
          end

          def ticket_details
            @_ticket_details ||= @params[:ticket].as_blueprint(view: :service_bot_ticket_confirmation, options: { notify_to: User.current }).deep_symbolize_keys!
          end
        end
      end
    end
  end
end
