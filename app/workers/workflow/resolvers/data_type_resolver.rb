# frozen_string_literal: true

module Workflow
  module Resolvers
    class DataTypeResolver
      TRUTHY_VALUES = %w[true 1 yes].freeze
      FALSY_VALUES = %w[false 0 no].freeze

      INTEGER_PATTERN = /^\-?\d+$/.freeze

      JSON_ARRAY_START = '['.freeze
      JSON_ARRAY_END = ']'.freeze
      JSON_OBJECT_START = '{'.freeze
      JSON_OBJECT_END = '}'.freeze

      FALLBACK_VALUE = {
        boolean: false,
        string: '',
        object: {}
      }.freeze

      def initialize(value, expected_type)
        @value = value
        @expected_type = expected_type
        @trimmed_value = value.is_a?(String) ? value.strip : value
      end

      def resolve
        return @value unless @value.is_a?(String)

        return fallback_value if trimmed_value.empty?

        case @expected_type
        when :string
          resolve_string
        when :boolean
          resolve_boolean
        when :number
          resolve_number
        when :array
          resolve_array
        when :object
          resolve_object
        else
          @value
        end
      end

      private

      attr_reader :value, :expected_type, :trimmed_value

      def resolve_string
        value
      end

      def resolve_boolean
        normalized_value = trimmed_value.downcase

        if TRUTHY_VALUES.include?(normalized_value)
          true
        elsif FALSY_VALUES.include?(normalized_value)
          false
        else
          value
        end
      end

      def resolve_number
        if trimmed_value.match?(INTEGER_PATTERN)
          trimmed_value.to_i
        else
          value
        end
      end

      def resolve_array
        if json_array?
          parse_json_array
        else
          trimmed_value
        end
      end

      def resolve_object
        if json_object?
          parse_json_object
        else
          value
        end
      end

      def json_array?
        trimmed_value.start_with?(JSON_ARRAY_START) && trimmed_value.end_with?(JSON_ARRAY_END)
      end

      def json_object?
        trimmed_value.start_with?(JSON_OBJECT_START) && trimmed_value.end_with?(JSON_OBJECT_END)
      end

      def parse_json_array
        parsed_array = JSON.parse(normalize_ruby_syntax(trimmed_value))
        validate_array_homogeneity(parsed_array)
        parsed_array
      rescue JSON::ParserError => e
        Rails.logger.info "[DATA_TYPE_RESOLVER] Error parsing JSON array: #{trimmed_value} - #{e.message}"
        value
      end

      def parse_json_object
        JSON.parse(normalize_ruby_syntax(trimmed_value))
      rescue JSON::ParserError => e
        Rails.logger.info "[DATA_TYPE_RESOLVER] Error parsing JSON object: #{trimmed_value} - #{e.message}"
        value
      end

      def fallback_value
        FALLBACK_VALUE.key?(expected_type) ? FALLBACK_VALUE[expected_type] : @value
      end

      # Convert Ruby hash syntax (=>) to JSON syntax (:) and handle unquoted symbol keys
      def normalize_ruby_syntax(str)
        # Convert Ruby hash arrow syntax to JSON colon syntax
        normalized = str.gsub(/\s*=>\s*/, ':')

        # Convert unquoted symbol keys to quoted string keys
        # This handles patterns like {test: 2} -> {"test": 2}
        normalized = normalized.gsub(/([{,]\s*)([a-zA-Z_][a-zA-Z0-9_]*)\s*:/, '\1"\2":')

        normalized
      end

      # Validate that all elements in an array have the same data type
      def validate_array_homogeneity(array)
        return if array.empty?

        first_element_type = array.first.class

        array.each do |element|
          current_type = element.class
          next if current_type == first_element_type

          raise JSON::ParserError, "Array contains mixed data types: expected all elements to be #{first_element_type}, but found #{current_type}"
        end
      end
    end
  end
end
