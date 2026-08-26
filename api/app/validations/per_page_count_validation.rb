# frozen_string_literal: true
class PerPageCountValidation < ApiValidation
  ALLOWED_VALUES = [30, 50, 80, 100].freeze

  attr_accessor :per_page_count

  validates :per_page_count, required: true, custom_numericality: { only_integer: true, greater_than: 0 }, custom_inclusion: { in: ALLOWED_VALUES }

end
