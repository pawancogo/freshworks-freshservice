# frozen_string_literal: true
class Ticket::ConversationFilterValidation < FilterValidation
  attr_accessor :order_by, :order_type, :include, :include_array

  validates :order_by, custom_inclusion: { in: Ticket::ConversationConstants::ALLOWED_ORDER_BY }
  validates :order_type, custom_inclusion: { in: Ticket::ConversationConstants::ALLOWED_ORDER_TYPE }
  validates :include, data_type: { rules: String }
  validate :validate_include, if: -> { errors[:include].blank? }

  def validate_include
    @include_array = [] and return unless include && private_api?
    @include_array = include.split(',').map!(&:strip)
    @include_array.delete('phone') if @include_array.include?('phone') && !Account.current.freshcaller_linked?
    return if @include_array.present? && (@include_array - Ticket::ConversationConstants::SIDE_LOADING).blank?
    errors.add(:include, :not_included, list: Ticket::ConversationConstants::SIDE_LOADING.join(', '))
  end
end
