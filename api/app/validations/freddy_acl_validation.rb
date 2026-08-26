# frozen_string_literal: true
class FreddyAclValidation < ApiValidation
  attr_accessor :user_id, :ids, :module, :scope

  validates :ids, data_type: { rules: Array }, allow_nil: true
  validates :module, custom_inclusion: { in: %w(solution_articles service_items hybrid groups ticket) }, required: true
  validates :user_id, required: true, numericality: { only_integer: true, message: 'should only be an integer' }
  validates :scope, custom_inclusion: { in: %w(DM GROUP) }, if: :mee_channel_sa_intent_disabled?
  validate :validate_user_exists
  validate :validate_ticket_context_meta, if: :ticket_module?

  private

  def ticket_module?
    @module.to_s == 'ticket'
  end

  def validate_user_exists
    return if errors.include?(:user_id) || errors.include?(:module)
    errors.add(:user_id, :user_not_found) if request_user.blank?
  end

  def validate_ticket_context_meta
    return if @meta.nil?
    return if errors.include?(:user_id)

    unless ParamsHelper.hash_like?(@meta)
      errors.add(:meta, :invalid_meta_structure)
      return
    end

    return unless validate_context_pair_presence && validate_context_type_allowed && validate_context_id_numericality
    validate_parent_ticket_and_access
  end

  def ticket_meta
    @ticket_meta ||= begin
      raw = @meta.respond_to?(:to_unsafe_h) ? @meta.to_unsafe_h : @meta.to_h
      raw.symbolize_keys
    end
  end

  def validate_context_pair_presence
    return true if ticket_meta[:context_id].present? && ticket_meta[:context_type].present?
    if ticket_meta[:context_id].blank? && ticket_meta[:context_type].blank?
      errors.add(:meta, :context_id_missing)
      return false
    end

    errors.add(:meta, ticket_meta[:context_id].present? ? :context_type_missing : :context_id_missing)
    false
  end

  def validate_context_type_allowed
    return true if Freddy::Acl::Ticket::ALLOWED_CONTEXT_TYPES.include?(ticket_meta[:context_type].to_s)

    errors.add(:meta, :invalid_ticket_context_type, allowed_types: Freddy::Acl::Ticket::ALLOWED_CONTEXT_TYPES.join(', '))
    false
  end

  def validate_context_id_numericality
    cid = ticket_meta[:context_id]
    return true if cid.blank? || cid.to_s.match?(/\A[+-]?\d+\z/)

    errors.add(:context_id, :invalid_context_id_numericality)
    false
  end

  def validate_parent_ticket_and_access
    return if request_user.blank?

    cid = ticket_meta[:context_id]
    visible = Freddy::Acl::Ticket.parent_ticket_from_context(cid)
    if visible.blank?
      errors.add(:context_id, :parent_ticket_not_found)
    elsif Freddy::Acl::Ticket.accessible_parent_ticket(cid, request_user, visible_ticket: visible).blank?
      errors.add(:context_id, :context_ticket_access_denied)
    end
  end

  def request_user
    @request_user ||= Account.current.users.find_by(id: user_id)
  end

  def mee_channel_sa_intent_disabled?
    Account.current.mee_channel_sa_intent_disabled?
  end
end
