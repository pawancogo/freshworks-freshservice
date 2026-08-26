# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Slack
      module TicketPrivateNote
        class AddPrivateNote
          include ServiceBot::ExperienceHandler::Slack::TicketFinder
          def initialize(params:)
            @params = params
          end

          def call
            add_private_note
            open_recent_conversation_form
          end

          private

          def add_private_note
            private_note.execute if private_note.valid?
          end

          def private_note
            @_private_note ||= ServiceBot::Services::TicketPrivateNote.new(params: note_params, ticket: ticket, channel_type: @params[:channel_type])
          end

          def note_params
            { note_body_attributes: { body_html: note_body } }
          end

          def note_body
            state['reply'].present? ? textbox_value('reply') : textbox_value('private_note')
          end

          def open_recent_conversation_form
            error_message = private_note.errors.full_messages.first
            ServiceBot::ExperienceHandler::Slack::TicketReply::OpenModal.new(params: @params, errors: error_message).call
          end
        end
      end
    end
  end
end
