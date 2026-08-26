# frozen_string_literal: true

module ServiceBot::Helpers
  module NoteHelper
    include ServiceBot::Helpers::TicketHelper
    include ArchivalConcern

    def get_ticket_by_id(display_id)
      Sharding.run_on_replica do
        (User.current.agent? ? Account.current.tickets.permissible(User.current).find_by(display_id: display_id) : nil) || User.current.tickets.visible.find_by(display_id: display_id) || fetch_archived_entity(display_id)
      end
    end

    def valid_ticket_reply?(ticket)
      send_message_response(:ticket_deleted_reply) and return unless ticket
      send_message_response(:cant_perform_action_on_archived_ticket) and return if ticket.archive_ticket?
      send_message_response(:ticket_reply_deny) and return unless User.current.customer? || User.current.privilege?(:reply_ticket) || ticket.requester_id.eql?(User.current.id)
      # TODO: [FS-33333] don't allow blank_comment
      handle_blank_comment(ticket, :reply) and return if @payload[:"reply_text_#{@payload[:ticket_id]}"].blank?
      true
    end

    def valid_private_note?(ticket)
      send_message_response(:ticket_deleted_private_note) and return unless ticket
      send_message_response(:cant_perform_action_on_archived_ticket) and return if ticket.archive_ticket?
      handle_blank_comment(ticket, :private_note) and return if @payload[:"private_note_text_#{@payload[:ticket_id]}"].blank?
      true
    end

    def handle_blank_comment(object, note_type)
      case @payload[:handle_error].to_sym
      when :new_card
        @message = note_type.eql?(:private_note) ? I18n.t('answer_bot.ticket_private_note_err') : I18n.t('answer_bot.ticket_reply_err')
      when :same_card
        construct_ticket_card_with_err(object, note_type)
      end
    end

    def construct_ticket_card_with_err(ticket, note_type)
      @message = nil
      error_msg = note_type.eql?(:private_note) ? I18n.t('answer_bot.ticket_private_note_err') : I18n.t('answer_bot.ticket_reply_err')
      build_ticket_response(ticket, error_msg)
      @response_hash[:reply_to_id] = @payload[:replyToId]
    end

    def build_note(ticket, note_build_attributes, note_type)
      begin
        note = ticket.notes.build(note_build_attributes)
        note.save_note!
      rescue
        send_message_response(:inline_response_exception) and return
      end
      build_note_response(note, note_type)
    end

    def build_note_response(note, note_type)
      @message = I18n.t("answer_bot.ticket_#{note_type}_message", human_display_id: note.notable.human_display_id)
      @response_hash[:values] = ::Ticket::NoteBlueprint.render_as_hash(note, view: :channel_reply, root: :note)
      @response_hash[:template] = :ticket_note
    end

    def send_message_response(msg_key, args = {})
      @message = I18n.t("answer_bot.#{msg_key}", **args)
    end
  end
end
