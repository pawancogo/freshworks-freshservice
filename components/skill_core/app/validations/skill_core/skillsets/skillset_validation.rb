# frozen_string_literal: true

module SkillCore
  module Skillsets
    class SkillsetValidation < ::ApiValidation
      attr_accessor :name, :description, :keywords, :sample_ticket_ids

      # create specific validations
      validates :name,
                data_type: { rules: String },
                required: { allow_nil: false, message: :missing_field },
                custom_length: { maximum: ::ApiConstants::MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short },
                on: :create

      validates :description,
                data_type: { rules: String },
                required: { allow_nil: false, message: :missing_field },
                custom_length: { maximum: ::ApiConstants::MAX_LENGTH_TEXT, minimum: 1, message: :too_long_too_short },
                on: :create

      # update specific validations

      validates :name,
                data_type: { rules: String, allow_nil: false },
                custom_length: { maximum: ::ApiConstants::MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short },
                on: :update

      validates :description,
                data_type: { rules: String, allow_nil: false },
                custom_length: { maximum: ::ApiConstants::MAX_LENGTH_TEXT, minimum: 1, message: :too_long_too_short },
                on: :update

      # common validations
      validates :keywords,
                data_type: { rules: Array, allow_nil: false },
                custom_length: {
                  maximum: SkillCore::Skillsets::Constants::KEYWORDS_MAX_COUNT,
                  message: :array_too_long,
                },
                array: { data_type: { rules: String, allow_nil: false, required: true } },
                if: -> { %i[create update].include?(validation_context) }

      validates :sample_ticket_ids,
                data_type: { rules: Array, allow_nil: false },
                custom_length: {
                  maximum: SkillCore::Skillsets::Constants::SAMPLE_TICKETS_MAX_COUNT,
                  message: :array_too_long
                },
                array: { data_type: { rules: Integer, allow_nil: false, required: true } },
                if: -> { %i[create update].include?(validation_context) }
    end
  end
end
