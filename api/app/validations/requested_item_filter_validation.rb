# frozen_string_literal: true
class RequestedItemFilterValidation < FilterValidation
  attr_accessor :order_by, :order_type

  validates :order_by, custom_inclusion: { in: ["created_at", "updated_at"] }
  validates :order_type, custom_inclusion: { in: ApiConstants::ORDER_TYPE }

  def initialize(request_params, item = nil, allow_string_param = true)
    super(request_params, item, allow_string_param)
  end
end