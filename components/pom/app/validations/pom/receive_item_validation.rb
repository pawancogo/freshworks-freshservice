# frozen_string_literal: true

class Pom::ReceiveItemValidation < ApiValidation
  attr_accessor :line_item_id, :received
  validates :line_item_id, custom_numericality: {only_integer: true, greater_than: 0}, required: true
  validates :received, custom_numericality: {only_integer: true, greater_than: 0}, required: true

  def initialize(request_params)
    super(request_params, nil, false)
  end
end
