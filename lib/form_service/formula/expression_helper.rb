# frozen_string_literal: true

module FormService
  module Formula
    # Helper module for converting formula expressions between different formats
    # Specifically handles conversion from evalserv format (#{}) to liquid format ({{}})
    module ExpressionHelper
      REPLACE_BRACES = {"'{{" => '#{', "}}'" => '}', '{{' => '#{', '}}' => '}'}.freeze
      # Convert expr in field_options from evalserv (#{}) to liquid ({{}}) format in serialized JSON
      # This is safe because we're modifying the JSON result, not the original @field_options
      #
      # @param fields_json [Array<Hash>] Array of field hashes containing field_options with expressions
      # @return [Array<Hash>] The modified fields_json with expressions converted to liquid format
      #
      # @example
      #   fields = [{ 'field_options' => { 'expr' => 'concat(#{name}, #{cost})' } }]
      #   ExpressionHelper.convert_expr_to_liquid_in_fields_json(fields)
      #   # => [{ 'field_options' => { 'expr' => 'concat({{name}}, {{cost}})' } }]
      def convert_expr_to_liquid_in_fields_json(fields_json)
        return unless fields_json.is_a?(Array)

        fields_json.each do |field_hash|
          convert_field_expr_to_liquid(field_hash)
          process_nested_fields_expr_conversion(field_hash)
        end
      end

      # Convert expression in a single field hash from evalserv to liquid format
      #
      # @param field_hash [Hash] A field hash containing field_options
      # @return [void] Modifies the field_hash in place
      def convert_field_expr_to_liquid(field_hash)
        field_opts = extract_field_options(field_hash)
        return unless field_opts

        expr_key = field_opts.key?('expr') ? 'expr' : :expr
        return unless should_convert_expr?(field_opts, expr_key)

        # Convert expression from evalserv format to liquid format
        # Example: "concat(#{name}, #{cost})" => "concat({{name}}, {{cost}})"
        field_opts[expr_key] = field_opts[expr_key].gsub(
          ::FormService::Formula::FieldConstants::EVALSERV_FORMAT_REGEX,
          '{{\1}}'
        )
      end

      def convert_field_expr_to_evalserv(field)
        field_opts = extract_field_options(field.to_hash)
        return unless field_opts

        expr_key = field_opts.key?('expr') ? 'expr' : (field_opts.key?(:expr) ? :expr : nil)
        return unless expr_key && field_opts[expr_key].is_a?(String) && field_opts[expr_key].include?('{{')

        # Make mutable copy and convert from liquid format to evalserv format
        # Same pattern as the model's convert_formula_placeholder_format method
        field_opts[expr_key] = +field_opts[expr_key]

        # REPLACE_BRACES maps: {"'{{" => '#{', "}}'" => '}', '{{' => '#{', '}}' => '}'}
        REPLACE_BRACES.each { |liquid_format, evalserv_format| field_opts[expr_key].gsub!(liquid_format, evalserv_format) }
      end

      # Extract field_options from a field hash (handles both string and symbol keys)
      #
      # @param field_hash [Hash] A field hash
      # @return [Hash, nil] The field_options hash if present and valid, nil otherwise
      def extract_field_options(field_hash)
        return unless field_hash.is_a?(Hash)

        field_opts = field_hash['field_options'] || field_hash[:field_options]
        field_opts if field_opts.is_a?(Hash)
      end

      # Check if expression should be converted from evalserv to liquid format
      #
      # @param field_opts [Hash] The field_options hash
      # @param expr_key [String, Symbol] The key for the expression ('expr' or :expr)
      # @return [Boolean] True if conversion is needed, false/nil otherwise
      def should_convert_expr?(field_opts, expr_key)
        expr_key &&
          field_opts[expr_key].is_a?(String) &&
          field_opts[expr_key].include?('#{')
      end

      # Process nested fields and sections, converting their expressions recursively
      #
      # @param field_hash [Hash] A field hash that may contain nested fields or sections
      # @return [void] Modifies nested fields in place
      def process_nested_fields_expr_conversion(field_hash)
        # Process nested fields (dependent fields)
        nested_fields = field_hash['fields'] || field_hash[:fields]
        convert_expr_to_liquid_in_fields_json(nested_fields) if nested_fields.present?

        # Process sections separately (they exist independently of nested fields)
        section_fields = field_hash['sections'] || field_hash[:sections]
        return unless section_fields.is_a?(Array)

        # Sections is an array of section objects, each with a 'fields' array
        section_fields.each do |section|
          section_inner_fields = section['fields'] || section[:fields]
          convert_expr_to_liquid_in_fields_json(section_inner_fields) if section_inner_fields.present?
        end
      end
    end
  end
end
