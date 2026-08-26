# frozen_string_literal: true

module Csat
  class SurveyTriggerFilterValidation < FilterValidation
    attr_accessor :query_hash

    FIELD_FORMATS = {
      'created_at' => { valid_types: ['Hash with valid dates', 'String'], validation: ->(v) { validate_created_at?(v) } },
      'trigger_created_by' => { valid_types: ['Array'], validation: ->(v) { v.is_a?(Array) && v.all? { |value| value.is_a?(Integer) } } },
      'trigger_type' => { valid_types: ['Integer'], validation: ->(v) { v.is_a?(Integer) } },
      'survey_id' => { valid_types: ['Array'], validation: ->(v) { v.is_a?(Array) && v.all? { |value| value.is_a?(String) } } },
      'name' => { valid_types: ['String'], validation: ->(v) { v.is_a?(String) } },
      'active' => { valid_types: ['Boolean'], validation: ->(v) { v.is_a?(TrueClass) || v.is_a?(FalseClass) } }
    }.freeze

    validates :query_hash, data_type: { rules: Array, allow_nil: true }, array: { data_type: { rules: Hash }, hash: {
        condition: { data_type: { rules: String, allow_nil: false, required: true } },
        operator: { data_type: { rules: String, allow_nil: false, required: true } },
        value: { required: true }
      }
    }

    validate :validate_query_hash, if: -> { query_hash.present? }

    private

    def validate_query_hash
      query_hash.each do |condition|
        field = condition['condition']
        unless Constants::ALLOWED_FILTER_FIELDS.include?(condition['condition'])
          errors.add(:condition, :not_included, list: Constants::ALLOWED_FILTER_FIELDS.join(', '))
          break
        end
        break unless validate_field_format(field, condition['value'])
      end
    end

    def validate_field_format(field, value)
      format_data = FIELD_FORMATS[field]
      if format_data && !format_data[:validation].call(value)
        errors.add("#{field}", :invalid_format, accepted: format_data[:valid_types].join(', '))
        return false
      end
      true
    end

    def self.validate_created_at?(value)
      return true if value.is_a?(String)
      return unless value.is_a?(ActionController::Parameters) && value.key?('from') && value.key?('to')
      begin
        from_date = DateTime.parse(value['from'])
        to_date = DateTime.parse(value['to'])
        return from_date <= to_date
      rescue ArgumentError
        return false
      end
    end
  end
end
