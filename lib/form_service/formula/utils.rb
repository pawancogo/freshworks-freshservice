# frozen_string_literal: true

module FormService
  module Formula
    module Utils
      # Resolves the output type for date fields based on date_only flag
      # Can be called as module method: Utils.resolve_date_output_type(field_options)
      # @param field_options [Hash] The field options hash
      # @return [String] 'date' if date_only is true, otherwise 'date_time'
      def self.resolve_date_output_type(field_options)
        (field_options&.dig('date_only') == 'true') ? 'date' : 'date_time'
      end

      private

      def formula_field?(field)
        true_value?(field.dig('field_options', 'formula'))
      end

      # Sanitize formula field expressions following the same pattern as workflow expressions
      def sanitize_formula_field_expressions(fields)
        return if fields.blank?

        fields.each do |field|
          next unless formula_field?(field)

          expression = field.dig('field_options', 'expr')
          next if expression.blank?

          sanitized_expression = sanitize_expression(expression)
          field['field_options']['expr'] = sanitized_expression
        end
      end

      # Sanitize expression following workflow expression sanitization pattern
      # This order preserves comparison operators (< >) while preventing XSS in copied content
      def sanitize_expression(expression)
        return expression if expression.blank?

        expression = +expression
        expression = escape_quotes(expression) # Escape to protect during sanitization (must be done first)
        expression = RailsFullSanitizer.sanitize(expression) # Remove HTML tags/content when expression is copied
        expression = CGI.unescapeHTML(expression) # Decode HTML entities such as (&lt;) to (<)
        expression.tr!('"', "'") # Convert double quotes to single quotes for evalserv
        expression
      end

      # Escape dangerous characters in expressions (exact same as workflow's escape_quotes method)
      def escape_quotes(expr)
        allowed_attrs = {
          "'" => '&apos;',
          '&' => '&amp;',
          '"' => '&quot;',
          '<' => '&lt;',
          '>' => '&gt;'
        }
        expr.gsub(/['&"<>]/, allowed_attrs)
      end

      # Formula field validation methods
      def formula_field_invalid?(field)
        formula_validator = formula_field_validator(field)
        return if formula_validator.valid?

        handle_item_errors(formula_validator.error)
        true
      end

      def field_being_archived?(field)
        true_value?(field.dig('field_options', 'archived'))
      end

      def field_being_deleted?(field)
        field['deleted'] == true || field[:deleted] == true
      end

      def true_value?(value)
        value == 'true' || value == true
      end

      def field_referenced_in_formula?(field)
        # Only check for update operations (when @item exists)
        return unless params[:action] == 'update' && @item.present?

        field_name = field['name'] || field[:name]
        return if field_name.blank? && private_api?

        # Use pre-computed referenced field names from controller
        # Return false if not initialized (e.g., when feature flag is disabled)
        return false if @formula_referenced_field_names.nil?

        item_field_name = private_api? ? field_name : field_name_by_id[field[:id] || field['id']]
        @formula_referenced_field_names.include?(item_field_name)
      end

      def formula_field_validator(field)
        FieldValidator.new(
          field,
          params[:action],
          @formula_referenced_field_names,
          @item,
          formula_default_operands,
          clone_operation?
        )
      end

      # Returns valid default operands for formula fields
      # Override in including class for module-specific operands
      # @return [Array<String>] List of valid default operand names
      def formula_default_operands
        @formula_default_operands ||= Catalog::ItemConstants::DEFAULT_FORMULA_FIELD_OPERANDS
      end

      def field_name_by_id
        return {} if @item.blank?
        @field_name_by_id ||= @item.flat_fields.each_with_object({}) { |field, result| result[field.id.to_s] = field.name }
      end

      def clone_operation?
        params[:action] == 'create' && params['clone_page'].present?
      end

      # Override valid_field_types in including class (e.g. Task uses Itil::ItTaskFormField::VALID_FIELD_TYPES)
      def valid_field_types
        Catalog::ItemFormField::VALID_FIELD_TYPES
      end

      def field_type_for_validation(field)
        (field[:type] || field['type']).to_i
      end

      def creating_field_with_invalid_type?(field)
        (field[:action] || field['action']) == 'create'.freeze &&
          valid_field_types.exclude?(field_type_for_validation(field))
      end

      # Override in including class for different naming (e.g. task form uses operand_name without account_id suffix)
      def formula_referenced_field_name(operand_name)
        "#{operand_name}_#{Account.current.id}"
      end

      def compute_referenced_field_names_for_item(item)
        return Set.new unless item&.flat_fields&.any?

        formula_fields = item.flat_fields.select(&:formula_field?)

        formula_fields.each_with_object(Set.new) do |formula_field, referenced_fields|
          expression = formula_field.field_options['expr']
          next if expression.blank?

          # Convert expression from #{...} format to {{...}} format if needed
          # This handles cases where formserv_fields conversion hasn't run yet
          expression = expression.gsub(FieldConstants::EVALSERV_FORMAT_REGEX, '{{\1}}') if expression.include?('#{')

          # Extract all operands enclosed in {{}}
          operands = expression.scan(FieldConstants::OPERAND_EXTRACTION_REGEX).flatten
          operands.each do |operand|
            operand_name = operand.strip
            # Only track custom fields as referenced (default fields like 'name', 'cost', 'category_name' cannot be deleted/archived)
            # This includes: cf_* fields, multi-select fields, multi-lookup fields, etc.
            referenced_fields.add(formula_referenced_field_name(operand_name)) unless formula_default_operands.include?(operand_name)
          end
        end
      end

      def sanitize_help_text(field)
        return unless formula_field?(field) && field.dig('field_options', 'help_text').present?

        field['field_options']['help_text'] = RailsFullSanitizer.sanitize field['field_options']['help_text']
      end
    end
  end
end
