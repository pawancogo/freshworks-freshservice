# frozen_string_literal: true
module Formserv
  module Formula
    module FieldMethods
      extend ActiveSupport::Concern

      included do
        before_save :convert_formula_placeholder_format, if: :formula_field?
      end

      DEFAULT_FORMULA_FIELD_LIMIT = 5

      # Placeholder format conversion mappings (same as ExpressionEvaluationService)
      REPLACE_BRACES = {"'{{" => '#{', "}}'" => '}', '{{' => '#{', '}}' => '}'}.freeze

      # Build field type mapping from Formserv constants
      LEGACY_FIELD_TYPES_HASH = Formserv::Constants::DEFAULT_LEGACY_FIELD_TYPES.to_h { |field| [field[0], field[2]] }

      # Formula field type to output type mapping
      # Note: date/datetime formula fields can use either custom_date_time (1007) or custom_date (1018)
      # depending on the form config. They are differentiated by date_only flag in field_options.
      FORMULA_TYPE_TO_OUTPUT = {
        LEGACY_FIELD_TYPES_HASH[:custom_text] => 'text',
        # - custom_decimal (1010): Stores decimal/floating point numbers (e.g., 3.14, 99.99)
        #   Uses 'decimal' database column type, maps to 'decimal' return type
        LEGACY_FIELD_TYPES_HASH[:custom_decimal] => 'decimal',
        # - custom_big_number (1021): Stores large integers (e.g., 1234567890, -500)
        #   Uses 'bigint' database column type, maps to 'number' return type
        LEGACY_FIELD_TYPES_HASH[:custom_big_number] => 'number',
        LEGACY_FIELD_TYPES_HASH[:custom_checkbox] => 'boolean',
        LEGACY_FIELD_TYPES_HASH[:custom_date_time] => 'date_time',
        LEGACY_FIELD_TYPES_HASH[:custom_date] => 'date_time'
      }.freeze

      DATE_FORMULA_TYPE_CODES = [
        LEGACY_FIELD_TYPES_HASH[:custom_date_time],
        LEGACY_FIELD_TYPES_HASH[:custom_date]
      ].freeze

      # Formula field column prefixes based on output type
      # Keys now match Va::Expression::Constants::VALID_RETURN_TYPES
      FORMULA_PREFIXES = {
        'text'      => 'formula_str_',
        'decimal'   => 'formula_dec_',
        'number'    => 'formula_num_',
        'boolean'   => 'formula_bool_',
        'date'      => 'formula_date_',
        'date_time' => 'formula_date_time_'
      }.freeze

      def formula_field?
        field_options.dig(:formula) == 'true'.freeze
      end

      # Returns true for field types introduced with itsm_sr_new_fields
      # (formula, rich text, attachment) that are not supported in
      # V1 portal, Employee Onboarding, Software Impact, or Freshcaller slider.
      def skip_field_type?
        formula_field? || rich_text_field? || attachment_field?
      end

      def formula_field_limit_value
        # Use class constant if defined, otherwise use default
        if self.class.const_defined?(:FORMULA_FIELD_LIMIT)
          self.class::FORMULA_FIELD_LIMIT
        else
          DEFAULT_FORMULA_FIELD_LIMIT
        end
      end

      # Analyze formula fields in one pass - returns count and used slot numbers
      # This avoids multiple iterations through the same fields
      # Uses same pattern as attachment_fields (line 19 in attachment/field_methods.rb)
      def analyze_formula_fields
        total_count = 0
        used_slot_numbers = []

        # Get all formula fields using flat_fields; uniq by name (field names don't change once created)
        # to avoid double-counting when same field appears in section and at top level
        formula_fields_list = @parent_form.flat_fields.select { |f| f.formula_field? && !f.deleted }.uniq(&:name)

        formula_fields_list.each do |field|
          total_count += 1

          # Collect used slot numbers from existing column names
          # For fields without column_name yet (being created in same batch), extract nil
          # This allows array subtraction to work correctly in compute_formula_column
          if field.column_name.present?
            match = field.column_name.match(formula_column_slot_regex)
            used_slot_numbers << match[1].to_i if match
          else
            # Add nil for fields without column_name yet (in-progress batch creation)
            # Array subtraction will ignore these nils
            used_slot_numbers << nil
          end
        end

        [total_count, used_slot_numbers]
      end

      def formula_limit_reached?(total_count)
        return unless total_count >= formula_field_limit_value

        errors.add(label.to_sym, 'Max custom fields reached')
        true
      end

      def compute_formula_column
        # Skip if column_name already exists (update action)
        return column_name if column_name.present?

        output_type = get_formula_output_type
        return unless output_type

        prefix = get_formula_prefix(output_type)
        return unless prefix

        total_count, used_slot_numbers = analyze_formula_fields

        # Check limit against total count
        return if formula_limit_reached?(total_count)

        # Find first available slot (reuses gaps after field deletion)
        available_slot = (formula_fields_slot_numbers - used_slot_numbers).first
        return unless available_slot

        generate_formula_column_name(prefix, available_slot)
      end

      # All possible slot numbers for formula fields
      def formula_fields_slot_numbers
        (1..formula_field_limit_value).to_a
      end

      # Compute expression_details dynamically for API response
      # Returns: { ui_expr: "...", other_entity_fields: { <entity_key>: [...] }, form_fields: [...] }
      # @param strip [Boolean] If true (default), strips cf_ prefix from field names. If false, keeps cf_ and adds account_id suffix
      def compute_expression_details_for_api(strip: true)
        expression = field_options.dig(:expr) || field_options.dig('expr')
        return if expression.blank?

        # Convert expression from #{...} format to {{...}} format if needed
        # This handles cases where formserv_fields conversion hasn't run yet (e.g., in blueprint context)
        expression = expression.gsub(::FormService::Formula::FieldConstants::EVALSERV_FORMAT_REGEX, '{{\1}}') if expression.include?('#{')

        operands = extract_operands_from_expression(expression)

        # Process all operands in a single pass for efficiency
        ui_expr, item_fields, form_fields = process_formula_operands(expression, operands, strip: strip)

        {
          ui_expr: ui_expr,
          other_entity_fields: {
            formula_entity_key => item_fields
          },
          form_fields: form_fields
        }
      end

      private

      def get_formula_output_type
        if DATE_FORMULA_TYPE_CODES.include?(type)
          ::FormService::Formula::Utils.resolve_date_output_type(field_options)
        else
          formula_type_to_output_mapping[type]
        end
      end

      def get_formula_prefix(output_type)
        formula_prefixes_mapping[output_type]
      end

      def generate_formula_column_name(prefix, slot_number)
        # formula field column name examples : formula_str_ri_01, formula_dec_ri_02
        "#{prefix}ri_#{"%02d" % slot_number}"
      end

      def formula_type_to_output_mapping
        FORMULA_TYPE_TO_OUTPUT
      end

      def formula_prefixes_mapping
        FORMULA_PREFIXES
      end

      # Override in subclass to match a different column naming convention.
      # Default matches catalog format: formula_str_ri_01 → captures "01"
      def formula_column_slot_regex
        ::FormService::Formula::FieldConstants::FORMULA_COLUMN_SLOT_REGEX
      end

      # Convert placeholder format from {{...}} to #{...} before saving
      # This ensures compatibility with formserv/evalserv which expect #{} format
      def convert_formula_placeholder_format
        # Access @field_options directly to avoid circular call to field_options method
        opts = instance_variable_get(:@field_options)
        return unless opts

        # Check both symbol and string keys
        expr_key = opts.key?(:expr) ? :expr : (opts.key?('expr') ? 'expr' : nil)
        return unless expr_key && opts[expr_key].present?

        # Make mutable copy and convert (same pattern as ExpressionEvaluationService)
        opts[expr_key] = +opts[expr_key]
        REPLACE_BRACES.each { |old_format, new_format| opts[expr_key].gsub!(old_format, new_format) }
      end

      # Extract operands from formula expression
      # Example: "concat({{name}}, {{cf_url_field_1}})" → ["name", "cf_url_field_1"]
      def extract_operands_from_expression(expression)
        expression.scan(/\{\{([^}]+)\}\}/).flatten.map(&:strip).uniq
      end

      # Process formula operands in a single pass - transforms, categorizes, and generates UI expression
      # This is more efficient than calling categorize_formula_operands + generate_ui_expression separately
      # @param expression [String] The formula expression
      # @param operands [Array<String>] List of operands extracted from expression
      # @param strip [Boolean] If true (default), strips cf_ prefix. If false, keeps cf_ and adds account_id suffix
      # @return [Array<String, Array, Array>] Returns [ui_expr, item_fields, form_fields]
      def process_formula_operands(expression, operands, strip: true)
        ui_expr = expression.dup
        item_fields = []
        form_fields = []

        operands.each do |operand|
          # Check if it's a default field (name, cost, category_name for catalog; title, description, due_date for task)
          if formula_default_operands.include?(operand)
            item_fields << operand
            # Default fields don't need transformation in ui_expr
            next
          end
          # Transform custom field operand (strip cf_/cf_cd_ prefix or add account_id)
          transformed = transform_operand_for_api(operand, strip)
          # Add to form_fields if transformation successful
          form_fields << transformed if transformed
          # Replace in UI expression if transformation successful
          ui_expr.gsub!("{{#{operand}}}", "{{#{transformed}}}") if transformed
        end

        [ui_expr, item_fields, form_fields]
      end

      # Transform operand based on strip mode
      # @param operand [String] The operand to transform
      # @param strip [Boolean] If true, strips cf_ prefix. If false, removes cd_ from dependent fields and adds account_id
      # @return [String, nil] Transformed operand or nil if account_id is missing for strip: false
      def transform_operand_for_api(operand, strip)
        if strip
          return operand.start_with?('cf_') ? operand.sub(/^cf_/, '') : (resolve_operand_to_api_name_for_strip(operand) || operand)
        end

        # Non-strip mode: Check if operand refers to an actual dependent field
        # Only remove cd_ if the field is actually dependent, otherwise keep it
        cleaned_operand = dependent_field_operand?(operand) ? operand.sub(/^cf_cd_/, 'cf_') : operand
        account_id = @parent_form&.account_id || Account.current.id
        account_id ? "#{cleaned_operand}_#{account_id}" : nil
      end

      # Check if an operand refers to an actual dependent/nested field
      # @param operand [String] The operand name (e.g., "cf_cd_nested_field")
      # @return [Boolean] True if the operand refers to a dependent field
      def dependent_field_operand?(operand)
        return false unless operand.start_with?('cf_cd_') && @parent_form

        # Build full field name with account_id suffix
        account_id = @parent_form.account_id || Account.current.id
        return false unless account_id

        full_name = "#{operand.sub(/^cf_cd_/, 'cf_')}_#{account_id}"
        # Find the exact field by name
        field = @parent_form.flat_fields.find { |f| f.name == full_name }
        # Check if it's a dependent field
        !!field&.dependent?
      end

      def resolve_operand_to_api_name_for_strip(operand)
        item = @parent_form
        # Line below can be removed if we face similar issues with Task or any other module.
        return unless item.is_a?(Catalog::Item)

        field = item.flat_fields.find do |f|
          !f.deleted && f.multi_select_field? && f.name_without_account_id_suffix == operand
        end
        field&.api_name(false)
      end

      # Override in including class for module-specific operands (e.g. ItTaskFormField uses task operands)
      def formula_default_operands
        Catalog::ItemConstants::DEFAULT_FORMULA_FIELD_OPERANDS
      end

      # Override in including class to change the entity key in expression_details response.
      # Catalog uses :item, task uses :task.
      def formula_entity_key
        :item
      end
    end
  end
end
