# frozen_string_literal: true
class Asset::FetchAssetDelegator < BaseDelegator
  attr_accessor :ci_type_id, :ticket, :ci_type, :user

  validate :validate_user, if: -> { self[:requester_id] }
  validate :validate_ticket, :validate_ticket_type, if: -> { self[:ticket_id] }
  validate :validate_ci_type, if: -> { self[:ci_type_id] }
  validate :validate_product_id, if: -> { self[:product_id] }

  private

  def initialize(record)
    @current_account = Account.current
    @ticket = @current_account.tickets.find_by(display_id: record[:ticket_id])
    @ci_type = Cmdb::CiType.find_from_cache(id: record[:ci_type_id]) if record[:ci_type_id]
    @user = @current_account.users.find_by(id: record[:requester_id]) if record[:requester_id]
    super(record)
  end

  def validate_user
    return if @user
    errors.add(:requester_id, :invalid_contact, id: self[:requester_id])
  end

  def validate_ticket
    return if !@ticket.nil?
    errors.add(:ticket_id, :invalid_parent_ticket, id: self[:ticket_id])
  end

  def validate_ci_type
    return if @ci_type
    errors.add(:ci_type_id, :invalid_ci_type, ci_type: self[:ci_type_id])
  end

  def validate_product_id
    return if @current_account.itil_products.find_by(id: self[:product_id])
    errors.add(:product_id, :invalid_product, product_id: self[:product_id])
  end

  def validate_loaner_filter_ticket
    return if @ticket && @ticket.loaner_service_request?
    errors.add(:ticket_id, :invalid_parent_ticket, id: self[:ticket_id])
  end

  def validate_fulfill_filter_ticket
    return if @ticket && @ticket.service_request?
    errors.add(:ticket_id, :invalid_parent_ticket, id: self[:ticket_id])
  end

  def validate_ticket_filter_ticket
    return if !(@ticket && @ticket.loaner_service_request?)
    errors.add(:ticket_id, :invalid_parent_ticket, id: self[:ticket_id])
  end

  def validate_ticket_type
    send("validate_#{self['filter_type']}_ticket")
  end
end
