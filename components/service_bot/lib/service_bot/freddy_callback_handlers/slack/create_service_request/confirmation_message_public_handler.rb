# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Slack
      module CreateServiceRequest
        class ConfirmationMessagePublicHandler
          include ServiceBot::Message::Slack::AutoTicketCreationMethods
          include ServiceBot::Message::Slack::StreamingMessageHandler

          def initialize(params:)
            @params = params
          end

          def call
            sync_response_to_ticket(bot: true, reply: incident_reply)
            close_auto_created_ticket
            handle_dm_thread_flow if dm_thread_support? && emoji_support?
            post_ticket_create_message_in_channel
            notify_user
          end

          private

          def handle_dm_thread_flow
            save_thread_id
            save_slack_meta_info
          end
          def emoji_support?
            thread_id && realm_id
          end

          def save_thread_id
            ServiceBot::MessageDeliveredHandler::Notification.new(params: { "channel_type": "SLACK", "item": { "ext_ch_msg_id": thread_id, "reference_id": ticket_reference_id(scope)[:reference_id] } }).call
          end

          def realm_id
            @params.dig('channel_context', 'external_group_id') || @params.dig('channel_context', 'ext_channel_id')
          end

          def thread_id
            @params.dig('channel_context', 'dm_thread_id') || @params.dig('channel_context', 'channel_thread_id')
          end

          def dm_thread_support?
            Account.current.slack_dm_thread_support? || Account.current.chat_ai_agent_studio_enabled?
          end

          def ticket_reference_id(scope)
            {
              reference_id: ServiceBot.thread_unique_ref_id(@params[:ticket].requester_id, @params[:ticket].display_id, 'ticket',  scope.downcase)
            }
          end

          def scope
            @params['channel_context']['scope']
          end

          def save_slack_meta_info
            ServicebotThread.non_auto_ticket.find_by(thread_id: thread_id, scope: "#{scope.downcase}_scope")&.update!(meta:{realm_id: realm_id })
          end

          def notify_user
            ServiceBot::Actions::PostMessage.new(payload: sr_created_payload).call
          end

          def sr_created_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: @params[:channel_context],
              template: :ticket_confirmation_thread,
              template_params: ticket_details
            ).dm_payload
          end

          def ticket_details
            @_ticket_details ||= @params[:ticket].as_blueprint(view: :service_bot_ticket_confirmation, options: { notify_to: User.current }).deep_symbolize_keys!
          end

          def post_ticket_create_message_in_channel
            if Account.current.slack_group_streaming?
              post_or_update_message(check_in_channel_payload)
            else
              ServiceBot::Actions::PostMessage.new(payload: check_in_channel_payload).call
            end
          end

          def check_in_channel_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: Account.current.slack_group_streaming? ? channel_context : @params[:channel_context],
              template: :simple_message,
              template_params: { message: I18n.t("answer_bot.slack.ticket_confirmation", ticket_url: "<#{ticket_details.dig(:ticket_link)}|##{ticket_details.dig(:human_display_id)} (#{ticket_details.dig(:subject).truncate(25)})>") }
            ).channel_payload
          end

          def incident_reply
            plain_text_url = "##{ticket_details.dig(:human_display_id)} (#{ticket_details.dig(:subject)&.truncate(25)  }) - #{ticket_details.dig(:ticket_link)}"
            I18n.t("answer_bot.slack.ticket_confirmation", ticket_url: plain_text_url)
          end

          def close_auto_created_ticket
            return unless va_auto_incident_creation_enabled? && auto_ticket.present?

            ServiceBot::Services::SaveResolutionNotes.new(auto_ticket).call
            auto_ticket.update(status: Ticket::TicketField::TicketStatus::CLOSED)
          end
        end
      end
    end
  end
end
