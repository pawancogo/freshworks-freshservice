# frozen_string_literal: true
class Itil::ApprovalDelegator < BaseDelegator
  validate :validate_approver_id, if: -> { @action.to_sym.eql?(:filter_approval) || @action.to_sym.eql?(:create) }
  validate :validate_delegatee_id, :validate_parent_id, if: -> { @action.to_sym.eql?(:filter_approval) }
  validate :ticket_status_validation, if: -> { @action.to_sym.eql?(:create) }
  validate :validate_approval_status, if: -> { @action.to_sym.eql?(:resend) }
  validate :approval_status_validation, if: -> { @action.to_sym.eql?(:update) }

  def initialize(params)
    super
    @ticket_id = params[:ticket_id]
    @parent_id = params[:parent_id]
    @parent = params[:parent]
    @delegatee_id = params[:delegatee_id]
    @approver_id = params[:approver_id]
    @approval_id = params[:id]
    @action = params[:action]
  end

  def ticket_status_validation
    ticket = Account.current.tickets.request_type_tickets.find_by(display_id: @ticket_id)
    errors.add(:ticket_id, :cannot_perform_action_on_closed_ticket) if ::Ticket::TicketField::TicketStatus::RESOLVED_STATUSES.include?(ticket.status)
  end

  def validate_approver_id
    return if @approver_id.nil?
    approver = Account.current.users.find_by(id: @approver_id)
    errors.add(:approver_id, :approver_not_found) unless approver
  end

  def validate_delegatee_id
    return if @delegatee_id.nil?
    delegatee = Account.current.users.find_by(id: @delegatee_id)
    errors.add(:delegatee_id, :delegatee_not_found) unless delegatee
  end

  def validate_parent_id
    return if @parent_id.nil?
    if @parent.eql?('ticket')
      parent_entity = Account.current.tickets.find_by(display_id: @parent_id) || Account.current.archived_tickets.find_by(display_id: @parent_id)
    else
      parent_entity = Account.current.itil_changes.find_by(display_id: @parent_id)
    end
    errors.add(:parent_id, :invalid_parent_id) unless parent_entity
    errors.add(:parent_id, :cant_perform_action_on_archived_ticket) if parent_entity.is_a?(Helpdesk::ArchivedDB::Ticket)
  end

  def validate_approval_status
    return if Account.current.approvals_writes_to_service?
    ticket = Account.current.tickets.request_type_tickets.find_by(display_id: @ticket_id)
    approval = ticket.approvals.by_service_id_or_id(id: @approval_id).first
    errors.add(:approval_id, :resend_approval_status_not_allowed) if approval && !approval.approval_status.eql?(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
  end

  def approval_status_validation
    return if Account.current.approvals_writes_to_service?
    ticket = Account.current.tickets.request_type_tickets.find_by(display_id: @ticket_id)
    approval = ticket.approvals.by_service_id_or_id(id: @approval_id).first
    errors.add(:approval_status, :update_approval_status_not_allowed, status: Itil::Approval::APPROVAL_TOKEN_BY_KEY[approval.approval_status].to_s) if approval && Set[Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected], Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]].include?(approval.approval_status)
  end
end
