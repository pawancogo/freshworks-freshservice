# frozen_string_literal: true

module Ticket
  class AddPrivateNoteWorker < BaseWorker
    sidekiq_options queue: :relatedtickets

    def perform(args)
      set_current_user(args)
      return if args[:ticket_ids].blank? || args[:note].blank?
      tickets = Account.current.tickets.visible.where(id: args[:ticket_ids])
      tickets.each do |ticket|
        begin
          add_private_note_for_ticket(ticket, args[:note])
        rescue StandardError => e
          handle_error(e, ticket)
        end
      end
    end

    private

    def add_private_note_for_ticket(ticket, info_note)
      note = ticket.notes.build(
        note_body_attributes: {body_html: info_note},
        private: true,
        source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note'],
        account_id: Account.current.id,
        user_id: User.current && User.current.id,
        from_email: ticket.friendly_reply_email,
        to_emails: [],
        cc_emails: []
      )
      note.save_note
    end

    def handle_error(exception, ticket)
      Rails.logger.error("Error while adding private note to ticket - #{ticket.id}. Exception: #{exception.class} Message: #{exception.message}")
    end

    def set_current_user(args)
      user_id = args[:user_id]
      return unless user_id
      User.reset_current_user
      user = Account.current.all_users.find_by(id: user_id)
      return unless user
      user.make_current
      TimeZone.set_time_zone
    end
  end
end
