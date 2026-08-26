# frozen_string_literal: true
module FormService
  module Attachment
    module Utils
      private

      def attachment_field?(field)
        field['type'] == ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment]
      end

      def custom_attachment_field?(field)
        field_type_val = field['field_type'] || field[:field_type]
        field_type_val.to_s == FormService::Constants::CUSTOM_ATTACHMENT_FIELD_TYPE
      end

      # Eg. [' PDF ', 'doc', '.XLS '] -> ['.pdf', '.doc', '.xls'] -> "[\".pdf\",\".doc\",\".xls\"]". [] -> "[]".
      def sanitize_attachment_types(field)
        allowed = field.dig('field_options', 'allowed_file_types')
        return if allowed.nil? || allowed == '[]'
        types = get_parsed_types(allowed)
        if types.blank?
          field['field_options']['allowed_file_types'] = '[]'
          return
        end
        field['field_options']['allowed_file_types'] = sanitized_types(types).to_json
      end

      def get_parsed_types(allowed)
        begin
          allowed.is_a?(String) ? JSON.parse(allowed) : allowed
        rescue JSON::ParserError
          Array(allowed)
        end
      end

      def sanitized_types(types)
        types.filter_map do |file_type|
          next if file_type.nil?
          sanitized = RailsFullSanitizer.sanitize(file_type.to_s).downcase.strip
          next if sanitized.empty?
          sanitized.start_with?('.') ? sanitized : ".#{sanitized}"
        end.uniq
      end

      def invalid_max_attachment_limit?(field, min_limit, max_limit)
        is_attachment_field = attachment_field?(field) || custom_attachment_field?(field)
        return false unless is_attachment_field
        limit = field.dig('field_options', 'max_attachment_limit')
        return true if limit.blank?
        limit_value = limit.to_i
        limit_value < min_limit || limit_value > max_limit
      end

      def get_invalid_file_types(field)
        return [] unless attachment_field?(field) || custom_attachment_field?(field)
        return [] unless Account.current&.whitelisted_attachment_extensions?
        # Shared-field derived fields: top-level string key only (same convention as field_options below).
        return [] if field.dig('derived') == true

        allowed = field.dig('field_options', 'allowed_file_types')
        return [] if allowed.blank? || allowed == '[]'

        allowed_types = sanitized_types(get_parsed_types(allowed))
        return [] if allowed_types.blank?

        whitelisted = sanitized_types(Account.current.whitelisted_attachment_extensions)
        allowed_types - whitelisted
      end
    end
  end
end
