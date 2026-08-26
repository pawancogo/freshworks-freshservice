# frozen_string_literal: true
module Offboarding
  module QueryHashValidationHelper
    def validate_request_filter_query_hash(query_hash, error_key, module_type)
      query_hash.each_with_index do |query, index|
        query_hash_validator = Offboarding::RequestFilterQueryHashValidation.new(query.merge(module_type: module_type), supported_custom_field_names(module_type))
        next if query_hash_validator.valid?
        message = ErrorHelper.format_error(query_hash_validator.errors, query_hash_validator.error_options)
        messages = message.is_a?(Array) ? message : [message]
        errors.add(:"#{error_key}[#{index}]", message: messages.map { |m| "#{m.field}: #{m.message}" }.join(' & '))
      end
    end

    def supported_custom_field_names(module_type)
      []
    end
  end
end
