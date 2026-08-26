# frozen_string_literal: true
module ServiceBot
  module ExperienceHandler
    module Msteams
      module TicketConfirmation
        module MessageHelper
          include ServiceBot::ExperienceHandler::Msteams::PayloadHelper
          include ServiceBot::EventHandlers::Concerns::ChatAiAgentChannelConcern

          def send_ticket_created_notification
            ServiceBot::Msteams::Notifications::TicketUpdateNotification.new(ticket_params).call
          end

          def ask_feedback
            return unless payload['ask_feedback']
            ServiceBot::Requests::ActionHandler::AskFeedback.new(params: { trace_id: payload['conversation_id'], emailId: profile_unique_id }).call
          end

          def ticket
            @_ticket ||= Account.current.tickets.find(@params[:ticket_id])
          end

          def ticket_params
            { ticket: ticket, message: @params[:message], user_email: User.current.email, ext_conversation_id: payload['ext_conversation_id'] || @params.dig(:action_block, :payload, :conversation, :id), ext_conversation_type: payload['ext_conversation_type'] || @params.dig(:action_block, :payload, :conversation, :conversationType) }
          end

          def ticket_confirmation_reference_group
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: { channel_type: 'ms_teams', group_id: channel_id, channel_thread_id: realm_thread_id },
              template: :group_ticket_create_reference,
              template_params: { message: I18n.t("answer_bot.ticket_created_reference", ticket_url: ServiceBot::Helpers::Ticket::UrlHelper.support_ticket_url(ticket), human_display_id: ticket.human_display_id), message_tab_url: ServiceBot::FreddyCallbackHandlers::Msteams::DeepLinkUrlHelper.message_tab_url }
            ).teams_channel_payload
          end

          def ticket_creation_message
            ServiceBot::Actions::MessagePayloadFactory.new(
              # For ext_conversation_type and id, first try to get from preserved form (copilot) and fall back to conversation object (Normal chat)
              context: { channel_type: 'ms_teams', group_id: channel_id, channel_thread_id: realm_thread_id, user_email: User.current.email, ext_conversation_id: payload['ext_conversation_id'] || @params.dig(:action_block, :payload, :conversation, :id), ext_conversation_type: payload['ext_conversation_type'] || @params.dig(:action_block, :payload, :conversation, :conversationType) },
              template: :msteams_ticket_confirmation_thread,
              template_params: { status: ticket_details.dig(:status, :name), due_by: ticket.due_by, subject: ticket_details.dig(:subject), ticket_link: ticket_details.dig(:ticket_link), human_display_id: ticket_details.dig(:human_display_id) }
            )
          end

          def conversational_support_enabled?
            (Account.current.conversational_support_in_slack_channel? && Account.current.va_summarize_enabled?) || chat_ai_agent_deployed_in_account_level?
          end

          def profile_unique_id
            @params[:app_users][0][:profile][:profile_unique_id]
          end

          def ticket_details
            @_ticket_details ||= ticket.as_blueprint(view: :service_bot_ticket_confirmation, options:  { notify_to: User.current }).deep_symbolize_keys!
          end

          private

          def channel_type_param
            super.presence || 'MS_TEAMS'
          end
        end
      end
    end
  end
end
