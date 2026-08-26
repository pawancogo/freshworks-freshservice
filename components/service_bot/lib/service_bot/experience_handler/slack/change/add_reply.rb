# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Slack
      module Change
        class AddReply
          include ServiceBot::ExperienceHandler::Slack::TicketFinder

          def initialize(params:)
            @params = params
          end

          def call
            save_reply
            open_recent_conversation_form
          end

          private

          def save_reply
            add_reply.execute if add_reply.valid?
          end

          def add_reply
            @_add_reply ||= ServiceBot::Services::ChangeReplyNote.new(params: note_params, change: change_ticket, channel_type: @params[:channel_type])
          end

          def note_params
            {
              user_id: User.current.id,
              private: false,
              body: textbox_value('reply')
            }
          end

          def open_recent_conversation_form
            ServiceBot::ExperienceHandler::Slack::Change::OpenChangeConversationModal.new(params: @params, errors: add_reply.errors.full_messages.first).call
          end
        end
      end
    end
  end
end
