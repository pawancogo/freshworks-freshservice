# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Slack
      module TicketPrivateNote
        class SavePrivateNote
          include ServiceBot::ExperienceHandler::Slack::TicketFinder
          def initialize(params:)
            @params = params
          end

          def call
            add_private_note ? success_view : failure_view
          end

          private

          def add_private_note
            private_note.execute if ticket && private_note.valid?
          end

          def private_note
            @_private_note ||= ServiceBot::Services::TicketPrivateNote.new(params: note_params, ticket: ticket, channel_type: @params[:channel_type])
          end

          def note_params
            { note_body_attributes: { body_html: note_body } }
          end

          def note_body
            textbox_value('private_note')
          end

          def success_view
            {
              "type": 'VIEW_UPDATE',
              "view": SlackBlockKitBuilder.new(template: :ticket_private_note_sent,
                                               params: { ticket: ticket,
                                                         url: url }).render
            }
          end

          def failure_view
            {
              "type": 'VIEW_UPDATE',
              "view": SlackBlockKitBuilder.new(
                template: :ticket_private_note_failed,
                params: { error: private_note.errors.messages[:base].first }
              ).render
            }
          end

          def url
            Rails.application.routes.url_helpers.support_ticket_url(id: ticket.display_id, host: ticket.portal_host, protocol: 'https')
          end
        end
      end
    end
  end
end
