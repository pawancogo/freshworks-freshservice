# frozen_string_literal: true
module ReferenceForm
  class ChoiceValidation < ApiValidation
    attr_reader :value, :position, :level, :data_temp_id, :dependent_ids, :choice

    CHOICE_LEVELS = [0, 1, 2]

    validates :value, required: true, data_type: { rules: String }, custom_length: { minimum: 1, maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long_too_short }
    validates :position, required: true, data_type: { rules: Integer, allow_nil: false }, numericality: { only_integer: true, minimum: 1 }
    validates :level, custom_inclusion: { in: CHOICE_LEVELS }
    validates :data_temp_id, data_type: { rules: String }

    validates :dependent_ids, data_type: { rules: Hash, allow_nil: true }
    validates :choice, data_type: { rules: Array }
  end
end
