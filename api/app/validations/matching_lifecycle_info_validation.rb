# frozen_string_literal: true
class MatchingLifecycleInfoValidation < ApiValidation
  attr_accessor :change_type

  validates :change_type, required: true, numericality: { greater_than: 0, only_integer: true, allow_nil: true }
end
