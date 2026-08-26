# frozen_string_literal: true
class Ticket::RelatedTicketDelegator < BaseDelegator
  include Redis::OthersRedis
  attr_accessor :assoc_ticket, :assoc_tickets, :failed_tickets

  validate :can_have_related_tkts?
  validate :check_parent_ticket
  validate :validate_assoc_ticket, if: -> { self[:ticket_id] || self[:ticket_ids] }

  def initialize(item, params)
    @item = item
    super(params)
  end
  private

  def check_parent_ticket
    errors.add(:parent_ticket, :not_a_major_ticket) if self[:action].in?(%w(fetch_child_tickets remove_minor_ticket)) && !@item.major_ticket?
    errors.add(:parent_ticket, :not_a_minor_ticket) if self[:action].in?(%w(fetch_parent_ticket remove_major_ticket)) && !@item.minor_ticket?
    errors.add(:parent_ticket, :not_for_minor_ticket) if self[:action].in?(%w(associate_child_tickets suggest_child_tickets)) && @item.minor_ticket?
    errors.add(:parent_ticket, :not_for_major_ticket, code: :ticket_is_already_parent) if self[:action].in?(%w(associate_parent_ticket suggest_parent_tickets)) && @item.major_ticket?
    errors.add(:parent_ticket, :ticket_already_has_parent, code: :ticket_already_has_parent) if self[:action].in?(%w(associate_parent_ticket suggest_parent_tickets)) && @item.minor_ticket?
  end

  def validate_ticket(ticket_id)
    ticket = association_scoper.visible.find_by(display_id: ticket_id)
    errors.add(:assoc_ticket, :no_ticket) and return unless ticket

    failed_tickets << ticket_id and return if self[:action].eql?('associate_child_tickets') && !ticket.orphan_ticket?
    if self[:action].eql?('associate_parent_ticket')
      errors.add(:assoc_ticket, :ticket_already_has_parent, code: :ticket_already_has_parent) and return if ticket.minor_ticket?
      errors.add(:assoc_ticket, :cannot_associate_with_self, code: :cannot_associate_with_self) and return if ticket.display_id == @item.display_id
    end
    ticket
  end

  def association_scoper
    WorkspaceStrategies::Scoper::AssociationScoper.new({ mod: :ticket, workspace: @item.workspace }).call_active_record_scope
  end

  def can_have_related_tkts?
    return if @item.visible? || (@item.service_request? && (additional_items_exists || !@item.orphan_ticket?))
    errors.add(:related_ticket, :related_tkts_not_allowed_for_this_tkt)
  end

  def validate_assoc_ticket
    if self[:action].in?(%w(associate_child_tickets))
      self.assoc_tickets = []
      self.failed_tickets = []
      self[:ticket_ids].each do |ticket_id|
        assoc_tickets << validate_ticket(ticket_id)
      end
    elsif self[:action].eql?('associate_parent_ticket')
      self.assoc_ticket = validate_ticket(self[:ticket_id])
    else
      self.assoc_ticket = validate_ticket(self[:ticket_id])
    end
    errors.uniq
  end

  def additional_items_exists
    get_others_redis_hash((Itil::RedisKeys::REQUEST_ITEM_SUMMARY % {account_id: @item.account_id, ticket_id: @item.id})).present?
  end
end
