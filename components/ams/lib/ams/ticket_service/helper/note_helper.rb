# frozen_string_literal: true

module Ams
  class TicketService
    module Helper
      module NoteHelper
        private

        def build_notes(ticket_obj, notes)
          return if notes.blank?

          if notes.is_a?(Array)
            notes.each do |note|
              build_note(ticket_obj, note)
            end
          else
            build_note(ticket_obj, notes)
          end
        end

        def build_note(ticket_obj, note)
          if note.is_a?(Hash)
            ticket_obj.notes.build(
              note_attributes(note[:body_html], note[:private])
            )
          else
            ticket_obj.notes.build(note_attributes(note))
          end
        end

        def note_attributes(note_body, note_private = true)
          {
            note_body_attributes: { body_html: Helpdesk::HtmlSanitizer.clean(note_body) },
            private: note_private,
            source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note'],
            user_id: User.current.id
          }
        end
      end
    end
  end
end
