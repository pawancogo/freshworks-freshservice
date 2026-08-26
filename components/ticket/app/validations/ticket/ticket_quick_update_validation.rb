# frozen_string_literal: true
class Ticket::TicketQuickUpdateValidation < ApiValidation
  attr_accessor :id, :assign, :value, :sub_value, :include

  validates :assign, required: true, custom_inclusion: { in: ::Ticket::ApiTicketConstants::ALLOWED_QUICK_ASSIGN_FIELDS, message: 'not_included' }
  validates :value, :sub_value, custom_numericality: { only_integer: true, allow_nil: true, greater_than_or_equal_to: 0 }
  validates :include, data_type: { rules: String }
  validate :validate_include, if: -> { errors[:include].blank? && include }

  def initialize(request_params, item = nil, allow_string_param = false)
    @item = item
    super
  end

  def validate_include
    valid_includes = ::Ticket::ApiTicketConstants::QUICK_ACTION_INCLUDE_PARAMS
    @include_array = include.split(',').map!(&:strip)
    invalid_includes = (@include_array - valid_includes) if @include_array.present?
    return unless invalid_includes.present?
    errors.add(:include, :not_included, list: valid_includes.join(', '))
  end
end
