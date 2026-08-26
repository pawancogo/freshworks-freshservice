# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Msteams
      module TicketPrivateNote
        class AddPrivateNote
          include ModalStateHelper
          def initialize(params:)
            @params = params
          end

          def call
            add_private_note ? send_notification : send_failed_notification
          end

          private

          def add_private_note
            private_note.execute if ticket && private_note.valid?
          end

          def private_note
            @_private_note ||= ServiceBot::Services::TicketPrivateNote.new(params: note_params, ticket: ticket, channel_type: @params[:channel_type])
          end

          def note_params
            { note_body_attributes: { body_html: private_note_text } }
          end

          def send_notification
            Ocs::MsTeams::DmScope::NotifyUsers.new(args).call
            update_current_card
          end

          def update_current_card
            Ocs::MsTeams::DmScope::Message::UpdateHook.new(update_hook_args).call
          end

          def send_failed_notification
            Ocs::MsTeams::DmScope::NotifyUsers.new(args.merge({
              error: private_note.errors.messages[:base].first
            })).call
            update_current_card
          end

          def args
            {
              channel_type: 'ms_teams',
              ticket_display_id: ticket_display_id,
              template: 'add_private_note_msteams',
              performer_id: User.current.id,
              private_note_text: private_note_text
            }
          end

          def update_hook_args
            {
              ticket_display_id: ticket_display_id,
              action_id: 'message',
              performer_id: User.current.id,
              channel_type: 'ms_teams',
              shift_name: shift_name,
              performer_action_reply_to_id: performer_action_reply_to_id,
              meta: callback_meta
            }
          end
        end
      end
    end
  end
end
