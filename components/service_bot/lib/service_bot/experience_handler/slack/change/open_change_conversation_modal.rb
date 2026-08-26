# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Slack
      module Change
        class OpenChangeConversationModal
          include ServiceBot::ExperienceHandler::Slack::TicketFinder
          include ServiceBot::Actions::ButtonAccessHelper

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
            {
              "type": 'VIEW_UPDATE',
              "view": SlackBlockKitBuilder.new(
                template: :open_reply_modal,
                params: {
                  "reply_access": user_can_reply?,
                  "private_note_access":  agent_change_access?(change_ticket),
                  "ticket_id": ticket_display_id,
                  "change": true,
                  "conversations": conversations,
                  "error_message": @errors
                }
              ).render
            }
          end

          def error_view
            {
              "type": 'VIEW_UPDATE',
              "view": SlackBlockKitBuilder.new(
                template: :simple_message_modal,
                params: { message: error_message, title: I18n.t('integrations.slack_template.note.add_reply') }
              ).render
            }
          end

          def conversation_access?
            change_ticket && user_can_reply?
          end

          def conversations
            ServiceBot::ExperienceHandler::Slack::RecentConversations.new(notes: notes).recent_conversations
          end

          def notes
            change_ticket.change_conversations(change_ticket).reverse
          end

          def user_can_reply?
            agent_change_access?(change_ticket) || requester_change_access?(change_ticket)
          end

          def error_message
            change_ticket.present? ? I18n.t('integrations.slack_template.ticket.no_access') : I18n.t('answer_bot.ticket_not_found')
          end
        end
      end
    end
  end
end
