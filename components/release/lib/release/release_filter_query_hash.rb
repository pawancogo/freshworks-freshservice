# frozen_string_literal: true
module Release
  class ReleaseFilterQueryHash < Itil::ItilFilterQueryHash
    AUTOCOMPLETE_FIELDS = %w[requester_id]

    private

    def deleted_custom_field_or_spam?(query)
      return true if ::Release::ReleaseFilterConstants.excluded_conditions.include?(query['condition']) && query['type'] != 'custom_field'
      super
    end

    def custom_field_table_scope?(query)
      Release::ReleaseFilterConstants.custom_fields_tables_scope_map.any? { |_key, scope| query['condition'].include?(scope) }
    end

    def get_custom_field_name_from_query(query)
      name = query['ff_name']
      if name.blank?
        table_scope_regex = Release::ReleaseFilterConstants.custom_fields_tables_scope_map.values.join('|')
        ff_name = query['condition'].gsub(/#{table_scope_regex}/, '')
        name = custom_field_name_alias_map[ff_name]
      end
      name
    end

    def transform_value_to_system(query)
      val = query['value']
      val = val.map { |h| h['id'] } if autocomplete_field?(query)
      val = convert_comma_to_dollar(val) if custom_or_category_field?(query)
      # Need to find the below code usage for filter query hash trasnformation logic and then add spec respectively. Thus commented for now.
      # return val if query['condition'].to_s.starts_with?('itil_release_additional_data')
      val.is_a?(Array) ? val.join(',') : val
    end

    def transform_value_to_presentable(query)
      construct_meta(query) if autocomplete_field?(query)
      val = query['value']
      val = val.is_a?(String) ? val.split(',') : Array(val) if ::Release::ReleaseFilterConstants.array_valued_operators.include?(query['operator'])
      custom_or_category_field?(query) ? convert_dollar_to_comma(val) : val
    end

    def condition_to_system_format(query)
      # Need to find the below code usage for filter query hash trasnformation logic and then add spec respectively. Thus commented for now.
      # ::Release::ReleaseFilterConstants.excluded_conditions always give ['deleted'] which wont pass with type check, need to find usage for this as well.
      # return {} if ::Release::ReleaseFilterConstants.excluded_conditions.include?(query['condition']) && query['type'] != 'custom_field'
      if query['type'] == 'custom_field'
        ff_name = "#{query['condition']}_#{Account.current.id}"
        {
          'condition' => "#{custom_field_table_scope(ff_name)}#{custom_field_alias_name_map[ff_name]}",
          'ff_name' => ff_name
        }
      else
        { 'ff_name' => 'default', 'condition' => sanitize_condition_param(query['condition']) }
      end
    end

    def custom_field_table_scope(ff_name)
      (Release::ReleaseFilterConstants.custom_fields_tables_scope_map.find { |col, _scope| custom_field_alias_name_map[ff_name].match(/^#{col}/) } || [])[1]
    end

    def ff_entries
      @ff_entries ||= current_context.release_fields_from_cache
    end

    def autocomplete_field?(query)
      ::Release::ReleaseFilterConstants.autocomplete_fields.include?(query['condition'])
    end

    def sanitize_condition_param(condition, reverse_lookup = false)
      (reverse_lookup ? Release::ReleaseFilterConstants.rename_conditions_mapping.key(condition) : Release::ReleaseFilterConstants.rename_conditions_mapping[condition]) || condition
    end

    def current_context_nested_fields
      current_context.release_nested_fields_from_cache
    end
  end
end
