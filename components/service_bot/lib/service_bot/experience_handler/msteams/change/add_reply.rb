# frozen_string_literal: true
module ServiceBot
  module ExperienceHandler
    module Msteams
      module Change
        class AddReply
          include ServiceBot::ExperienceHandler::Msteams::PayloadHelper
          include ServiceBot::ExperienceHandler::Msteams::TicketFinder

          def initialize(params:)
            @params = params
          end

          def call
            save_reply
            open_recent_conversation_form
          end

          private

          def save_reply
            reply_note.execute if reply_note.valid?
          end

          def reply_note
            @_reply_note ||= ServiceBot::Services::ChangeReplyNote.new(params: note_params, change: change_ticket, channel_type: @params[:channel_type])
          end

          def note_params
            {
              user_id: User.current.id,
              private: false,
              body: payload['note_text']
            }
          end

          def open_recent_conversation_form
            ServiceBot::ExperienceHandler::Msteams::Change::OpenChangeConversationForm.new(params: @params, errors: reply_note.errors.full_messages.first).call
          end
        end
      end
    end
  end
end
