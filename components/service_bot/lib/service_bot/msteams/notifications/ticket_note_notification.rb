# frozen_string_literal: true
class ServiceBot::Msteams::Notifications::TicketNoteNotification
  include ServiceBot::Msteams::Notifications::TicketNotificationHelper

  def initialize(args)
    @message = args[:message]
    @note = args[:object]
    @arguments = args[:arguments]
    @ticket = @note.notable
    @workspace_id = args[:workspace_id]
  end

  def call
    send_ticket_note_notification
  end

  private

  def send_ticket_note_notification
    ServiceBot::Actions::PostMessage.new(payload: payload).call
  end

  def payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: dm_context,
      template: :ticket_note_notification,
      template_params: notify_params
    ).teams_dm_payload
  end

  def notify_params
    ::Ticket::NoteBlueprint.render_as_hash(@note, view: :channel_notification, root: :note, meta: meta)
                           .merge(translations: { note_type: I18n.t("answer_bot.templates.#{note_type}") })
                           .merge(buttons: buttons_list)
  end

  def note_type
    @arguments&.dig(:note_type) ? "#{@arguments.dig(:note_type)}_note" : 'comment'
  end
end
