# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Gchat
      module CreateServiceRequest
        class ConfirmationMessagePublicHandler
          include ServiceBot::Message::Gchat::StreamingMessageHandler

          def initialize(params:)
            @params = params
          end

          def call
            post_ticket_create_message_in_channel
          end

          private

          def ticket_details
            @_ticket_details ||= @params[:ticket].as_blueprint(view: :service_bot_ticket_confirmation, options: { notify_to: User.current }).deep_symbolize_keys!
          end

          def post_ticket_create_message_in_channel
            post_or_update_message(check_in_channel_payload)
          end

          def check_in_channel_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context,
              template: :gchat_simple_message,
              template_params: ticket_confirmation_params
            ).channel_payload
          end

          def ticket_confirmation_params
            id = ticket_details.dig(:human_display_id).to_s
            url = ticket_details.dig(:ticket_link).to_s
            # Card text uses HTML for links, not Markdown
            ticket_link = (id.present? && url.present?) ? "<a href=\"#{ERB::Util.html_escape(url)}\">##{ERB::Util.html_escape(id)}</a>" : ""
            { message: I18n.t(
              "integrations.service_bot.gchat.ticket_confirmation",
              ticket: "ticket",
              subject: ERB::Util.html_escape(ticket_details.dig(:subject).to_s),
              ticket_link: ticket_link)
            }
          end
        end
      end
    end
  end
end
