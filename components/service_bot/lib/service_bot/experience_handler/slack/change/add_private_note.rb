# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Slack
      module Change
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
            @_private_note ||= ServiceBot::Services::ChangePrivateNote.new(params: note_params, change: change_ticket, channel_type: @params[:channel_type])
          end

          def note_params
            {
              user_id: User.current.id,
              private: true,
              body: note_body
            }
          end

          def note_body
            state['reply'].present? ? textbox_value('reply') : textbox_value('private_note')
          end

          def open_recent_conversation_form
            ServiceBot::ExperienceHandler::Slack::Change::OpenChangeConversationModal.new(params: @params, errors: private_note.errors.full_messages.first).call
          end
        end
      end
    end
  end
end
