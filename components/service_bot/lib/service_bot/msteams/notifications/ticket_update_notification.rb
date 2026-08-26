# frozen_string_literal: true
class ServiceBot::Msteams::Notifications::TicketUpdateNotification
  include ServiceBot::Msteams::Notifications::TicketNotificationHelper
  include ServiceBot::Message::PayloadTypeResolver
  def initialize(args)
    @message = args[:message]
    @ticket = args[:ticket]
    @arguments = args[:arguments]
    @user_email = args[:user_email]
    @params = args.fetch(:params, {})
    @workspace_id = args[:workspace_id]
    @ext_conversation_id = args[:ext_conversation_id]
    @ext_conversation_type = args[:ext_conversation_type]
  end

  def call
    send_ticket_update_notification
  end

  private

  def send_ticket_update_notification
    ServiceBot::Actions::PostMessage.new(payload: payload).call
  end

  def payload
    if Account.current.mee_msteams_streaming?
      @params[:channel_context] ||= dm_context
      dm_or_streaming_payload(template: :ticket_card, template_params: notify_params)
    else
      ServiceBot::Actions::MessagePayloadFactory.new(
        context: dm_context,
        template: :ticket_card,
        template_params: notify_params
      ).teams_dm_payload
    end
  end

  def notify_params
    view = @ticket.service_request? ? :channel_service_request_card : :channel_card
    response_hash = ::Ticket::TicketBlueprint.render_as_hash(@ticket, view: view, root: :ticket, meta: meta)
                                             .merge(buttons: buttons_list)
    return response_hash if @arguments.nil?
    response_hash.tap do |output|
      output[:ticket][:status] = @arguments[:status] if @arguments[:status]
      output[:ticket][:priority] = @arguments[:priority] if @arguments[:priority]
    end
  end
end
