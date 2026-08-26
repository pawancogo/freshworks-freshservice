# frozen_string_literal: true
class BusinessCalendarPolicyValidation < ApiValidation
  attr_reader :module_type, :workspace_id, :data, :name, :description, :conditions

  validates :module_type, data_type: { rules: String }, required: true, custom_inclusion: { in: BusinessCalendarPolicy::MODULE_TYPES.keys.map(&:to_s) }
  validates :name, required: true, data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long }
  validates :description, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long }
  validates :data, data_type: { rules: Hash }, required: true
  validates :conditions, data_type: { rules: Hash, required: true, allow_nil: false },
            custom_length: { maximum: 1, minimum: 1, message: :too_long_too_short, element_type: :key },
            hash: {
              any: { data_type: { rules: Array, allow_nil: false, required: false }, custom_length: { minimum: 0, maximum: BusinessCalendarPolicy::MAX_CONDITIONS, element_type: :conditions } },
              all: { data_type: { rules: Array, allow_nil: false, required: false }, custom_length: { minimum: 0, maximum: BusinessCalendarPolicy::MAX_CONDITIONS, element_type: :conditions } },
            }
end
