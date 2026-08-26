# frozen_string_literal: true

class TicketReplyTranslationHandler
  def initialize(args)
    @account = Account.current
    @args = args
  end

  def call
    store_translated_reply
  ensure
    send_notifications
  end

  private

  def store_translated_reply
    reply.create_conv_store_note(translation_content, ticket.conv_store_id)
  end

  def send_notifications
    reply.send_reply_notification(@args[:options])
    reply.notify_requesters_in_channels
  end

  def translation_content
    { translated_body_html: @args[:translated_body_html] }
  end

  def reply
    @_reply ||= @account.notes.find_by(id: @args[:reply_id])
  end

  def ticket
    @_ticket ||= reply.notable
  end
end
