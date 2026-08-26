# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Slack
      module TicketPrivateNote
        class OpenModal
          include ServiceBot::ExperienceHandler::Slack::TicketFinder
          def initialize(params:)
            @params = params
          end

          def call
            private_note_privilege? ? success_view : failure_view
          end

          private

          def success_view
            {
              "type": 'VIEW_UPDATE',
              "view": SlackBlockKitBuilder.new(
                template: :open_private_note_modal,
                params: {
                  ticket: ticket
                }
              ).render
            }
          end

          def failure_view
            {
              "type": 'VIEW_UPDATE',
              "view": SlackBlockKitBuilder.new(
                template: :ticket_private_note_failed,
                params: { error: I18n.t('integrations.slack_template.ticket.no_access') }
              ).render
            }
          end

          def private_note_privilege?
            ticket && User.current.agent? && User.current.privilege?(:manage_tickets)
          end
        end
      end
    end
  end
end
