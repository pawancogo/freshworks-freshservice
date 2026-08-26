# frozen_string_literal: true
module ReferenceForm
  class FieldsFilterValidation < FilterValidation
    attr_accessor :workspace_id, :order_by, :filter

    validates :workspace_id, data_type: { rules: String, allow_nil: false }
    validates :order_by, custom_inclusion: { in: FieldConstants::SORT_BY_FIELDS.keys.map(&:to_s), ignore_string: :allow_string_param }
    validates :filter, custom_inclusion: { in: FieldConstants::FILTER_TYPES.keys.map(&:to_s), ignore_string: :allow_string_param }
  end
end
