# frozen_string_literal: true

class Ticket::Channel::ConversationsController < ::Ticket::ConversationsController
  include ServiceBotConcern

  before_action :verify_note_permission, only: :create
  before_action :load_parent_ticket, only: [:create, :reply]
  before_action :reply_access?, only: :reply
  before_action :note_access? , only: :create
  before_action :check_create_privilege, only: :create

  private

  def verify_note_permission
    render_request_error :request_invalid, 403 if current_user.customer? && params['private']
  end

  def note_access?
    forbidden unless user_permissible?
  end

  def user_permissible?
    current_user.customer? ? (@ticket.requester_id == current_user.id) : current_user.has_ticket_permission?(@ticket)
  end

  def reply_access?
    return if current_user.agent? && (current_user.privilege?(:reply_ticket) && current_user.has_ticket_permission?(@ticket))
    forbidden
  end

  def load_parent_ticket
    @ticket = current_account.tickets.visible.find_by_param(params[:id], current_account)
    log_and_render_404 unless @ticket
  end
end
