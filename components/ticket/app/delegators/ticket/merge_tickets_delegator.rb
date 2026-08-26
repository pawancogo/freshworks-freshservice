# frozen_string_literal: true
class Ticket::MergeTicketsDelegator < BaseDelegator
  validate :valid_target_ticket
  validate :valid_source_tickets, unless: :source_ticket_present?
  validate_for_account :valid_source_target_workspace, mode: :msp

  private

  attr_reader :source, :target, :source_tickets, :target_ticket, :source_tickets_display_ids

  def initialize(params, source_tickets, target_ticket)
    @source = params.dig(:source, :ticket_ids)
    @target = params.dig(:target, :ticket_id)
    @source_tickets = source_tickets
    @source_tickets_display_ids = source_tickets.map(&:display_id)
    @target_ticket = target_ticket
  end

  def source_ticket_present?
    source_tickets.present?
  end

  def valid_source_tickets
    invalid_ticket_ids = source - source_tickets_display_ids
    return unless invalid_ticket_ids.present?
    errors.add(:source_tickets, I18n.t('api_error_messages.merge.invalid_tickets', list: invalid_ticket_ids.join(', ')))
  end

  def valid_target_ticket
    return unless target_ticket.nil?
    errors.add(:target_tickets, I18n.t('api_error_messages.merge.invalid_tickets', list: target))
  end

  def valid_source_target_workspace
    errors.add(:source_tickets, I18n.t('api_error_messages.merge.client_mismatch')) if source_tickets.any? { |ticket| ticket.workspace_id != target_ticket.workspace_id }
  end
end
