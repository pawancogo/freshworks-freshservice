# frozen_string_literal: true

class ServiceBot::Actions::ConfirmationMessage
  def initialize(payload:)
    @payload = payload
  end

  def call
    set_current_user
    ServiceBot::Actions::PostMessage.new(payload: dm_confirmation_payload).call
  end

  private

  def dm_confirmation_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: dm_context,
      template: :post_dm_confirmation,
      template_params: notify_params
    ).dm_payload
  end

  def notify_params
    ticket.as_blueprint(view: :service_bot_ticket_confirmation, options: notify_options).merge(buttons: buttons).deep_symbolize_keys!
  end

  def dm_context
    { user_email: @payload[:user_email], channel_type: 'slack', realm_workspace_id: @payload[:workspace_id]}
  end

  def notify_options
    { notify_to: user }
  end

  def ticket
    @_ticket ||= Account.current.tickets.find_by(display_id: @payload[:ticket_id])
  end

  def user
    @_user ||= Account.current.users.find_by(email: @payload[:user_email])
  end

  def set_current_user
    user.make_current
  end

  def buttons
    ServiceBot::Actions::ButtonsHelper.new(params: { ticket: ticket }).construct_buttons_list([:conversation_reply, :requested_items, :ticket_approval_status])
  end
end
