# frozen_string_literal: true

module ListView
  module Framework
    # Generic filter validator
    # Validates filter parameters based on entity configuration
    # Supports nested structures including:
    # - Grouping conditions (basic-filters, advanced-filters)
    # - Nested fields within conditions (nested_fields)
    # - Custom fields (cf_*) with options.column_name
    class FilterValidator
      include AdvancedFilterNormalizer

      # Grouping condition types that can contain nested all/any arrays
      GROUPING_CONDITIONS = %w[basic-filters advanced-filters].freeze

      # Operators that don't require a value
      VALUE_OPTIONAL_OPERATORS = %w[is_not_provided is_provided is_empty is_not_empty].freeze

      attr_reader :params, :entity_config, :errors, :action

      def initialize(params, entity_config, action = :create)
        @params = params
        @entity_config = entity_config
        @action = action
        @errors = {}
      end

      # Validate all parameters
      def valid?
        validate_name
        validate_visibility
        validate_query_hash_exclusivity
        validate_query_hash
        validate_advanced_query_hash
        validate_order_by
        validate_order_type
        validate_per_page

        @errors.empty?
      end

      # Get error messages
      def error_messages
        @errors.values.flatten
      end

      private

      # Validate filter name
      def validate_name
        if action == :create && params[:name].blank?
          @errors[:name] = ['is required']
        elsif params[:name].present? && params[:name].to_s.length > 255
          @errors[:name] = ['is too long (maximum 255 characters)']
        end
      end

      # Validate visibility is present for create action
      # Visibility is required to determine filter access (private, group, all)
      def validate_visibility
        return unless action == :create

        @errors[:visibility] = ['This field cannot be empty'] if params[:visibility].nil?
      end

      # Validate that query_hash and advanced_query_hash are mutually exclusive
      # Allow query_hash: null when advanced_query_hash is present
      def validate_query_hash_exclusivity
        has_query_hash = query_hash_present?
        has_advanced_query_hash = advanced_query_hash_present?

        # Allow query_hash: null when advanced_query_hash is present
        # But reject if query_hash has actual values
        return unless has_query_hash && has_advanced_query_hash

        @errors[:query_hash] = ['cannot be present when advanced_query_hash is provided']
        @errors[:advanced_query_hash] = ['cannot be present when query_hash is provided']
      end

      # Validate query hash
      def validate_query_hash
        # Skip validation if advanced_query_hash is present (allow query_hash: null)
        return if advanced_query_hash_present?

        query_hash = params[:query_hash]
        return if query_hash.blank? || query_hash.nil?

        unless query_hash.is_a?(Array)
          @errors[:query_hash] = ['must be an array']
          return
        end

        index = 0
        while index < query_hash.length
          validate_query_condition(query_hash[index], index)
          index += 1
        end
      end

      # Validate advanced query hash
      def validate_advanced_query_hash
        # Skip validation if query_hash is present
        return if query_hash_present?

        advanced_query_hash = params[:advanced_query_hash]
        return if advanced_query_hash.blank?

        validate_advanced_query_hash_structure(advanced_query_hash)
        return if @errors[:advanced_query_hash].present?

        validate_advanced_query_hash_conditions(advanced_query_hash)
      end

      # Validate advanced query hash structure
      def validate_advanced_query_hash_structure(advanced_query_hash)
        unless advanced_query_hash.is_a?(Hash)
          @errors[:advanced_query_hash] = ['must be a hash']
          return
        end

        return if advanced_query_hash_keys?(advanced_query_hash)

        @errors[:advanced_query_hash] = ['must contain "all" and/or "any" keys']
      end

      # Check if advanced query hash has required keys
      def advanced_query_hash_keys?(advanced_query_hash)
        key_present?(advanced_query_hash, 'all') || key_present?(advanced_query_hash, 'any')
      end

      # Check if hash has key (string or symbol)
      def key_present?(hash, key)
        hash.key?(key) || hash.key?(key.to_sym)
      end

      # Validate advanced query hash conditions
      def validate_advanced_query_hash_conditions(advanced_query_hash)
        all_conditions = get_advanced_condition(advanced_query_hash, 'all')
        any_conditions = get_advanced_condition(advanced_query_hash, 'any')

        validate_advanced_conditions(all_conditions, 'all', 'advanced_query_hash') if all_conditions
        validate_advanced_conditions(any_conditions, 'any', 'advanced_query_hash') if any_conditions
      end

      # Get advanced condition value (handles both string and symbol keys)
      def get_advanced_condition(advanced_query_hash, key)
        advanced_query_hash[key] || advanced_query_hash[key.to_sym]
      end

      # Check if query_hash is present (has actual values, not null)
      def query_hash_present?
        params.key?(:query_hash) && params[:query_hash].present?
      end

      # Check if advanced_query_hash is present (has actual values, not null)
      def advanced_query_hash_present?
        params.key?(:advanced_query_hash) && params[:advanced_query_hash].present?
      end

      # Validate advanced filter conditions array
      # Recursively handles nested structures (groupings, nested_fields)
      def validate_advanced_conditions(conditions, match_type, prefix = 'advanced_query_hash')
        return if conditions.blank?

        unless conditions.is_a?(Array)
          @errors["#{prefix}[#{match_type}]"] = ['must be an array']
          return
        end

        index = 0
        while index < conditions.size
          condition = conditions[index]
          error_key = "#{prefix}[#{match_type}][#{index}]"

          # Handle grouping conditions (basic-filters, advanced-filters)
          if grouping_condition?(condition)
            validate_grouping_condition(condition, error_key)
          # Handle conditions with nested_fields
          elsif nested_fields?(condition)
            validate_condition_with_nested_fields(condition, index, error_key)
          else
            validate_query_condition(condition, index, "#{prefix}[#{match_type}]")
          end
          index += 1
        end
      end

      # Check if condition is a grouping type (basic-filters, advanced-filters)
      def grouping_condition?(condition)
        cond = condition['condition'] || condition[:condition]
        GROUPING_CONDITIONS.include?(cond)
      end

      # Check if condition has nested_fields
      def nested_fields?(condition)
        condition['nested_fields'].present? || condition[:nested_fields].present?
      end

      # Validate a grouping condition (basic-filters, advanced-filters)
      # Allow empty all/any arrays ([]); only require that at least one key is present
      def validate_grouping_condition(condition, error_key)
        has_all = condition.key?('all') || condition.key?(:all)
        has_any = condition.key?('any') || condition.key?(:any)
        unless has_all || has_any
          @errors[error_key] = ['grouping condition must have all or any array']
          return
        end

        all_conditions = condition['all'] || condition[:all]
        any_conditions = condition['any'] || condition[:any]
        # Recursively validate nested conditions (skip when array is empty)
        validate_advanced_conditions(all_conditions, 'all', error_key) if all_conditions.present?
        validate_advanced_conditions(any_conditions, 'any', error_key) if any_conditions.present?
      end

      # Validate a condition that has nested_fields
      def validate_condition_with_nested_fields(condition, index, error_key)
        # Validate the parent condition (e.g., journey_config_name)
        validate_nested_parent_condition(condition, error_key)

        # Validate nested_fields structure
        nested = condition['nested_fields'] || condition[:nested_fields]
        validate_nested_fields_structure(nested, error_key)
      end

      # Validate the parent condition of a nested_fields structure
      def validate_nested_parent_condition(condition, error_key)
        field_name = condition['condition'] || condition[:condition]

        if field_name.blank?
          @errors[error_key] = ['condition is required']
          return
        end

        return if supports_nested_fields?(field_name) || entity_config.filterable?(field_name)

        @errors[error_key] = ["invalid field for nested filters: #{field_name}"]
      end

      # Check if field supports nested_fields
      def supports_nested_fields?(field_name)
        entity_config.nested_field_parents.include?(field_name)
      end

      # Validate nested_fields structure
      # Allow empty all/any arrays ([]); only require that at least one of the keys is present
      def validate_nested_fields_structure(nested, parent_error_key)
        unless nested.is_a?(Hash)
          @errors["#{parent_error_key}[nested_fields]"] = ['must be a hash']
          return
        end

        has_all = nested.key?('all') || nested.key?(:all)
        has_any = nested.key?('any') || nested.key?(:any)
        unless has_all || has_any
          @errors["#{parent_error_key}[nested_fields]"] = ['must have all or any array']
          return
        end

        all_conditions = nested['all'] || nested[:all]
        any_conditions = nested['any'] || nested[:any]
        # Validate nested custom field conditions (skip when array is empty)
        validate_custom_field_conditions(all_conditions, "#{parent_error_key}[nested_fields][all]") if all_conditions.present?
        validate_custom_field_conditions(any_conditions, "#{parent_error_key}[nested_fields][any]") if any_conditions.present?
      end

      # Validate custom field conditions (cf_*)
      def validate_custom_field_conditions(conditions, error_prefix)
        return if conditions.blank?

        unless conditions.is_a?(Array)
          @errors[error_prefix] = ['must be an array']
          return
        end

        index = 0
        while index < conditions.size
          condition = conditions[index]
          error_key = "#{error_prefix}[#{index}]"
          validate_custom_field_condition(condition, error_key)
          index += 1
        end
      end

      # Validate a single custom field condition
      def validate_custom_field_condition(condition, error_key)
        unless condition.is_a?(Hash)
          @errors[error_key] = ['must be a hash']
          return
        end

        field_name = condition['condition'] || condition[:condition]
        operator = condition['operator'] || condition[:operator]
        options = condition['options'] || condition[:options]

        # Validate field name exists
        if field_name.blank?
          @errors[error_key] = ['condition is required']
          return
        end

        # Validate operator exists
        if operator.blank?
          @errors[error_key] ||= []
          @errors[error_key] << 'operator is required'
        end

        # Custom fields (cf_*) require options.column_name
        validate_custom_field_options(options, error_key) if field_name.to_s.start_with?('cf_')
      end

      # Validate options for custom field condition
      def validate_custom_field_options(options, error_key)
        if options.blank?
          @errors[error_key] ||= []
          @errors[error_key] << 'options is required for custom fields'
          return
        end

        column_name = options['column_name'] || options[:column_name]
        return if column_name.present?

        @errors[error_key] ||= []
        @errors[error_key] << 'options.column_name is required for custom fields'
      end

      # Validate single query condition
      def validate_query_condition(condition, index, prefix = 'query_hash')
        error_key = "#{prefix}[#{index}]"
        return @errors[error_key] = ['must be a hash'] unless condition.is_a?(Hash)

        field_name = condition['condition'] || condition[:condition]
        operator = condition['operator'] || condition[:operator]
        value = condition['value'] || condition[:value]

        validate_field_name(field_name, index, error_key)
        validate_operator(field_name, operator, index, error_key)
        validate_value(value, operator, index, error_key)
        validate_date_field(field_name, condition, index, error_key)
      end

      # Validate field name
      def validate_field_name(field_name, index, error_key)
        if field_name.blank?
          @errors[error_key] = ['condition is required']
        elsif !entity_config.filterable?(field_name)
          @errors[error_key] = ["invalid field: #{field_name}"]
        end
      end

      # Validate operator
      def validate_operator(field_name, operator, index, error_key)
        if operator.blank?
          @errors[error_key] ||= []
          @errors[error_key] << 'operator is required'
        elsif field_name.present?
          validate_operator_for_field(field_name, operator, index, error_key)
        end
      end

      # Validate operator is valid for the field
      def validate_operator_for_field(field_name, operator, index, error_key)
        valid_operators = entity_config.operators_for_field(field_name)
        return if valid_operators.include?(operator.to_s)

        @errors[error_key] ||= []
        @errors[error_key] << "invalid operator '#{operator}' for field '#{field_name}'"
      end

      # Validate value
      def validate_value(value, operator, index, error_key)
        return unless value.blank? && !VALUE_OPTIONAL_OPERATORS.include?(operator.to_s)

        @errors[error_key] ||= []
        @errors[error_key] << 'value is required'
      end

      # Validate date field
      def validate_date_field(field_name, condition, index, error_key)
        return unless field_name.present? && entity_config.date_fields.include?(field_name)

        validate_date_value(condition, index, error_key)
      end

      # Validate date field value (params use symbol keys via deep_symbolize_keys)
      def validate_date_value(condition, index, error_key)
        value = condition['value'] || condition[:value]
        operator = condition['operator'] || condition[:operator]

        return unless operator.in?(%w[with_in is_between]) && value.is_a?(Hash)
        return unless value[:from].blank? || value[:to].blank?

        @errors[error_key] ||= []
        @errors[error_key] << 'date range requires both from and to values'
      end

      # Validate order_by
      def validate_order_by
        return if params[:order_by].blank?

        order_by = params[:order_by].to_s
        valid_sort_fields = entity_config.sort_fields.map { |f| f[:key].to_s }

        return if valid_sort_fields.include?(order_by)

        @errors[:order_by] = ["must be one of: #{valid_sort_fields.join(', ')}"]
      end

      # Validate order_type
      def validate_order_type
        return if params[:order_type].blank?

        order_type = params[:order_type].to_s
        return if %w[asc desc].include?(order_type)

        @errors[:order_type] = ['must be asc or desc']
      end

      # Validate per_page
      def validate_per_page
        return if params[:per_page].blank?

        per_page = params[:per_page].to_i
        return if entity_config.per_page_options.include?(per_page)

        @errors[:per_page] = ["must be one of: #{entity_config.per_page_options.join(', ')}"]
      end
    end
  end
end
