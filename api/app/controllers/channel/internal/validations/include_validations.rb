# frozen_string_literal: true
module Channel
  module Internal
    module Validations
      class IncludeValidations < ApiValidation
        attr_accessor :include, :include_array
        validates :include, data_type: { rules: String, allow_nil: true }
        validate :validate_include_data, if: -> { validation_error[:include].blank? && include }

        def initialize(params)
          super(params)
          # since we are not involving any model to hold the validation error
          # we had to initialize the error here to be used everywhere.
          @validation_error = ActiveModel::Errors.new(self)
        end

        def errors
          validation_error
        end

        private

        attr_reader :validation_error

        def validate_include_data
          @include_array = include.split(',').map!(&:strip)
          validation_error.add(:include, message: 'invalid include parameter') unless include_array.include?('system_user_id')
        end
      end
    end
  end
end
