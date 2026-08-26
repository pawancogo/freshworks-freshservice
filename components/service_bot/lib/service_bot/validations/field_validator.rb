# frozen_string_literal: true
module ServiceBot
  module Validations
    class FieldValidator
      include ActiveModel::Validations
      attr_accessor :field, :value, :error_options
      def initialize(field:, value:)
        @field = field
        @value = value
        @error_options = {}
      end
      validates :value,
                data_type: { rules: String },
                presence: true,
                custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING },
                if: -> { field.field_type.eql?('custom_text') }
      validates :value,
                data_type: { rules: String },
                presence: true,
                custom_length: { maximum: ApiConstants::MAX_LENGTH_TEXT },
                if: -> { field.field_type.eql?('custom_paragraph') }
      validates :value,
                presence: true,
                numericality: { only_integer: true, message: 'should only be an integer' },
                if: -> { field.field_type.eql?('custom_number') }
      validates :value,
                presence: true,
                numericality: { only_integer: false },
                format: { with: /\A\d+(\.\d{1,2})?\z/, message: 'should be a decimal with up to 2 decimal places' },
                if: -> { field.field_type.eql?('custom_decimal') }
      validates :value,
                inclusion: { in: [true, 'true' ] },
                if: -> { field.field_type.eql?('custom_checkbox') }
      validate :valid_url?, if: -> { field.field_type.eql?('custom_url') }
      validate :valid_date?, if: -> { field.field_type.eql?('custom_date') }
      validate :valid_dropdown_value?, if: -> { field.field_type.eql?('custom_dropdown') }

      def valid_date?
        DateTime.iso8601(@value)
      rescue
        errors.add(:value, :invalid_date_time_format)
      end

      def valid_dropdown_value?
        choices = @field.choices.map(&:value)
        return if choices.include?(@value)
        errors.add(:value, :invalid_dropdown_value)
      end

      def valid_url?
        uri = URI.parse(@value)
        return if uri.is_a?(URI::HTTP) || uri.is_a?(URI::HTTPS)
        errors.add(:value, :invalid_url)
      rescue URI::InvalidURIError
        errors.add(:value, :invalid_url)
      end
    end
  end
end
