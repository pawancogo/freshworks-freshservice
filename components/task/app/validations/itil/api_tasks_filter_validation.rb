# frozen_string_literal: true
class Itil::ApiTasksFilterValidation < ApiValidation
  attr_accessor :status
  validates :status, allow_nil: true, data_type: { rules: String }, custom_inclusion: { in: Itil::ApiChildObjectConstants::Tasks::STATUS_FIELD_KEYS }
end
