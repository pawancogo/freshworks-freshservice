# frozen_string_literal: true
class Ticket::Freshdesk::TicketValidation < ApiValidation
  attr_accessor :fd_ticket_id

  validate :validate_duplicate_assoc
  validates :fd_ticket_id, required: true, custom_numericality: { only_integer: true, greater_than: 0, allow_nil: true, ignore_string: :allow_string_param }, if: proc { |_x| validation_context.eql?(:create) }

  def initialize(request_params, item, allow_string_param = false)
    @item = item
    super
  end

  def validate_duplicate_assoc
    return unless fd_ticket_id.present?
    if validation_context.eql?(:create)
      ir = Account.current.freshdesk_account.integrated_resources.find_by(remote_integratable_id: fd_ticket_id)
    elsif validation_context.eql?(:update)
      ir = Account.current.freshdesk_account.integrated_resources.where('remote_integratable_id = (?) and local_integratable_id != (?)', fd_ticket_id, @item.id)
    end
    errors.add(:fd_ticket_id, :invalid_freshdesk_ticket) if ir.present?
  end
end
