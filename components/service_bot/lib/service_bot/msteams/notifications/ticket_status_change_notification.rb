# frozen_string_literal: true
class ServiceBot::Msteams::Notifications::TicketStatusChangeNotification
  include ServiceBot::Msteams::Notifications::TicketNotificationHelper
  def initialize(args)
    @message = args[:message]
    @ticket = args[:object]
    @workspace_id = args[:workspace_id]
  end

  def call
    send_ticket_status_change_notification
  end

  private

  def send_ticket_status_change_notification
    ServiceBot::Actions::PostMessage.new(payload: payload).call
  end

  def payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: dm_context,
      template: :ticket_status_change_notification,
      template_params: notify_params
    ).teams_dm_payload
  end

  def notify_params
    ::Ticket::TicketBlueprint.render_as_hash(@ticket, view: :channel_notification, root: :ticket, meta: meta)
                             .merge(buttons: buttons_list)
  end
end
