# frozen_string_literal: true
module Journeys
  module QueryHashValidationHelper
    # Grouping conditions that contain nested all/any arrays
    GROUPING_CONDITIONS = %w[basic-filters advanced-filters].freeze

    def validate_request_filter_query_hash(query_hash, error_key, module_type)
      index = 0
      while index < query_hash.size
        query = query_hash[index]
        validator = Journeys::QueryHashValidation.new(query.merge(module_type: module_type))
        add_query_hash_errors(validator, :"#{error_key}[#{index}]") unless validator.valid?
        index += 1
      end
    end

    def validate_adv_request_filter_query_hash(adv_query_hash, error_key, module_type)
      adv_query_hash.each do |match_cond, queries|
        # Skip if queries is not an array (invalid structure)
        next unless queries.is_a?(Array)

        index = 0
        while index < queries.size
          query = queries[index]
          validate_adv_request_filter_query(query, error_key, index, match_cond, module_type) if query.is_a?(Hash)
          index += 1
        end
      end
    end

    def validate_adv_request_filter_query(query, error_key, index, match_cond, module_type)
      condition = query['condition'] || query[:condition]

      # Handle grouping conditions (basic-filters, advanced-filters)
      if GROUPING_CONDITIONS.include?(condition)
        validate_grouping_condition_query(query, error_key, index, match_cond, module_type)
        return
      end

      # Validate the query itself
      validator = Journeys::QueryHashValidation.new(query.merge(module_type: module_type))
      add_query_hash_errors(validator, :"#{error_key}[#{match_cond}][#{index}]") unless validator.valid?

      # Validate nested_fields if present
      validate_nested_fields_query(query, error_key, index, match_cond, module_type) if query['nested_fields'].present?
    end

    # Validate a grouping condition (basic-filters, advanced-filters)
    def validate_grouping_condition_query(query, error_key, index, match_cond, module_type)
      nested_error_key = "#{error_key}[#{match_cond}][#{index}]"
      return unless validate_grouping_structure(query, nested_error_key, module_type)

      validate_nested_queries_by_key(query, nested_error_key, 'all', module_type)
      validate_nested_queries_by_key(query, nested_error_key, 'any', module_type)
    end

    def validate_grouping_structure(query, nested_error_key, module_type)
      validator = Journeys::QueryHashValidation.new(query.merge(module_type: module_type))
      return true if validator.valid?

      add_query_hash_errors(validator, :"#{nested_error_key}")
      false
    end

    def validate_nested_queries_by_key(query, nested_error_key, key, module_type)
      items = query[key] || query[key.to_sym]
      return unless items.is_a?(Array)

      nested_index = 0
      while nested_index < items.size
        nested_query = items[nested_index]
        validate_adv_request_filter_query(nested_query, nested_error_key, nested_index, key, module_type) if nested_query.is_a?(Hash)
        nested_index += 1
      end
    end

    # Validate nested_fields within a query
    def validate_nested_fields_query(query, error_key, index, match_cond, module_type)
      nested_fields = query['nested_fields'] || query[:nested_fields]
      return unless nested_fields.is_a?(Hash)

      nested_error_key = "#{error_key}[#{match_cond}][#{index}][nested_fields]"
      validate_nested_fields_by_key(nested_fields, nested_error_key, 'all')
      validate_nested_fields_by_key(nested_fields, nested_error_key, 'any')
    end

    def validate_nested_fields_by_key(nested_fields, nested_error_key, match_cond)
      items = nested_fields[match_cond] || nested_fields[match_cond.to_sym]
      return unless items.is_a?(Array)

      nested_index = 0
      while nested_index < items.size
        nested_query = items[nested_index]
        validate_custom_field_condition(nested_query, nested_error_key, nested_index, match_cond) if nested_query.is_a?(Hash)
        nested_index += 1
      end
    end

    # Validate a custom field condition (cf_*)
    def validate_custom_field_condition(query, error_key, index, match_cond)
      error_index_key = :"#{error_key}[#{match_cond}][#{index}]"
      condition = query['condition'] || query[:condition]
      operator = query['operator'] || query[:operator]
      options = query['options'] || query[:options]

      # Validate condition exists
      if condition.blank?
        errors.add(error_index_key, messages: 'condition is required')
        return
      end

      # Validate operator exists
      if operator.blank?
        errors.add(error_index_key, messages: 'operator is required')
        return
      end

      # Custom fields (cf_*) require options.column_name
      return unless condition.to_s.start_with?('cf_')
      return unless options.blank? || (options['column_name'] || options[:column_name]).blank?

      errors.add(error_index_key, messages: 'options.column_name is required for custom fields')
    end

    def add_query_hash_errors(query_hash_validator, error_key)
      message = ErrorHelper.format_error(query_hash_validator.errors, query_hash_validator.error_options)
      messages = message.is_a?(Array) ? message : [message]
      errors.add(error_key, messages: messages.map { |m| "#{m.field}: #{m.message}" }.join(' & '))
    end
  end
end
