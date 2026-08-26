# frozen_string_literal: true
module ServiceBot::Actions::ButtonAccessHelper
  def reply_access?
    (User.current.agent? && User.current.privilege?(:reply_ticket)) || (User.current.customer? && User.current.customer_ticket_reply_permission?(ticket: @ticket))
  end

  def private_note_access?
    User.current.agent? && @ticket.accessible_in_helpdesk?(User.current)
  end

  def update_properties_access?
    User.current.privilege?(:edit_ticket_properties)
  end

  def show_ticket_approval_status?
    User.current.agent? && show_approval_approval_status?
  end

  def show_approval_approval_status?
    @ticket.approval_status.present? && !@ticket.approval_status.in?([Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:not_requested], Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]])
  end

  def show_approval_form?
    [:requested, :peer_responded].include?(Itil::Approval::APPROVAL_TOKEN_BY_KEY[@approval.approval_status])
  end

  def show_requested_items?
    @ticket.service_request? && @ticket.requested_catalog_items.size > 0
  end

  def show_other_details?
    @approval.approvable_custom_fields.present? || @approval.approvable.attachments.present?
  end

  def agent_change_access?(change)
    return false unless User.current.agent?
    User.current.has_change_permission?(change) ? User.current.privilege?(:create_changes) || User.current.privilege?(:edit_changes) : false
  end

  def requester_change_access?(change)
    (change.requester_id).eql?(User.current.id)
  end
end
