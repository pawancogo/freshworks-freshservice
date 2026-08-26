# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Msteams
      module ModalStateHelper
        private

        def ticket
          @_ticket ||= Account.current.tickets.find_by(display_id: ticket_display_id)
        end

        def ticket_display_id
          preserved_context['ticket_display_id']
        end

        def preserved_context
          @_preserved_context ||= private_metadata.presence
        end

        def private_metadata
          JSON.parse(@params.dig(:action_block, :payload, :value, :value))
        end

        def private_note_text
          @params.dig(:action_block, :payload, :value, :private_note_text)
        end

        def performer_action_reply_to_id
          @params.dig(:action_block, :payload, :replyToId)
        end

        def shift_name
          JSON.parse(@params.dig(:action_block, :payload, :value, :value))['shift_name']
        end

        def notification_log_id
          JSON.parse(@params.dig(:action_block, :payload, :value, :value))['notification_log_id']
        end

        def callback_meta
          { "callback_meta": { "notification_log_id": notification_log_id } }
        end
      end
    end
  end
end
