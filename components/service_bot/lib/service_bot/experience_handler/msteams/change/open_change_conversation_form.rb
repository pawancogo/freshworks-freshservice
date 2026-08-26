# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Msteams
      module Change
        class OpenChangeConversationForm
          include ServiceBot::Actions::ButtonAccessHelper
          include ServiceBot::ExperienceHandler::Msteams::TicketFinder

          def initialize(params:, errors: nil)
            @params = params
            @errors = errors
          end

          def call
            if conversation_access?
              open_conversation_form
            else
              error_view
            end
          end

          private

          def open_conversation_form
            ServiceBot::Actions::MessagePayloadFactory.new(
              template: :open_conversation_form,
              template_params: {
                reply_access: user_can_reply?,
                private_note_access: agent_change_access?(change_ticket),
                ticket_id: ticket_display_id,
                change: true,
                conversations: conversations,
                error_message: @errors,
                height: height,
                width: 'medium'
              }
            ).task_fetch_payload
          end

          def error_view
            ServiceBot::Actions::MessagePayloadFactory.new(
              template: :_error_card,
              template_params: {
                message: error_message
              }
            ).task_fetch_payload
          end

          def conversation_access?
            change_ticket && user_can_reply?
          end

          def conversations
            ServiceBot::ExperienceHandler::Msteams::RecentConversations.new(notes: notes).recent_conversations
          end

          def notes
            change_ticket.change_conversations(change_ticket).reverse
          end

          def height
            'medium' if conversations.length > 1
          end

          def user_can_reply?
            agent_change_access?(change_ticket) || requester_change_access?(change_ticket)
          end

          def error_message
            change_ticket.present? ? I18n.t('answer_bot.templates.ticket_no_access') : I18n.t('answer_bot.ticket_not_found')
          end
        end
      end
    end
  end
end
