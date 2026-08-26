# frozen_string_literal: true
module Change
  class ChangeFilterQueryHash < Itil::ItilFilterQueryHash
    include Itil::LookupMethods
    AUTOCOMPLETE_FIELDS = %w[requester_id]

    private

    def deleted_custom_field_or_spam?(query)
      return true if ChangeFilterConstants.excluded_conditions.include?(query['condition']) && query['type'] != 'custom_field'
      super
    end

    def custom_field_table_scope?(query)
      ChangeFilterConstants.custom_fields_tables_scope_map.any? { |_key, scope| query['condition'].include?(scope) }
    end

    def get_custom_field_name_from_query(query)
      name = query['ff_name']
      return name if name.present?
      table_scope_regex = ChangeFilterConstants.custom_fields_tables_scope_map.values.join('|')
      ff_name = query['condition'].gsub(/#{table_scope_regex}/, '')
      custom_field_name_alias_map[ff_name]
    end

    def transform_value_to_system(query)
      val = query['value']
      val = val.map { |h| h['id'] } if autocomplete_field?(query) || lookup_field?(query)
      val = convert_comma_to_dollar(val) if custom_or_category_field?(query)
      return val if query['condition'].to_s.starts_with?('itil_change_additional_data')
      return val.each_with_object([]) { |val, arr| arr << { 'id' => val.to_s } } if lookup_field?(query)
      val.is_a?(Array) ? val.join(',') : val
    end

    def transform_value_to_presentable(query)
      fetch_lookup_field_value
      construct_meta(query) if autocomplete_field?(query) && !itam_fields_to_ignore_for_meta?(query)
      val = query['value']
      if lookup_field?(query)
        lookup_field_meta(query)
        val = val.map { |hsh| hsh["id"] }
      end
      val = val.is_a?(String) ? val.split(',') : Array(val) if ChangeFilterConstants.array_valued_operators.include?(query['operator'])
      custom_or_category_field?(query) ? convert_dollar_to_comma(val) : val
    end

    def condition_to_system_format(query)
      return {} if ChangeFilterConstants.excluded_conditions.include?(query['condition']) && query['type'] != 'custom_field'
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
      (ChangeFilterConstants.custom_fields_tables_scope_map.find { |col, _scope| custom_field_alias_name_map[ff_name].match /^#{col}/ } || [])[1]
    end

    def ff_entries
      @ff_entries ||= current_context.change_fields_from_cache
    end

    def autocomplete_field?(query)
      ChangeFilterConstants.autocomplete_fields.include?(query['condition'])
    end

    def itam_fields_to_ignore_for_meta?(query)
      if Account.current.itam_powered_from_device42?
        ChangeFilterConstants.itam_fields_to_ignore.include?(query['condition'])
      else
        false
      end
    end

    def sanitize_condition_param(condition, reverse_lookup = false)
      (reverse_lookup ? ChangeFilterConstants.rename_conditions_mapping.key(condition) : ChangeFilterConstants.rename_conditions_mapping[condition]) || condition
    end

    def current_context_nested_fields
      current_context.change_nested_fields_from_cache
    end

    def fetch_datasource_map(queries)
      queries.each_with_object({}) do |data, hsh|
        next if data['datasource'].blank?
        datasource = LookupFields::Constants::DATA_SOURCE_CLASSES[data['datasource'].to_i]
        datasource ||= data['datasource'].to_s.split('_').last
        hsh[datasource] ||= []
        hsh[datasource].concat(data['value'].map { |val| val["id"] })
      end
    end

    def lookup_field?(query)
      query['datasource'].present?
    end

    def get_source_values(query, source)
      values = query['value'].map { |hsh| hsh['id'].to_s }
      meta[sanitize_condition_param(query['condition'], true)] = @datasource_values[source].select do |val|
        val['datasource'] = query['datasource'] if values.include?(val[:id].to_s)
      end
    end

    def lookup_field_meta(query)
      datasource = LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[query['datasource'].to_i]&.to_sym
      datasource ||= query['datasource'].split('_').last
      get_source_values(query, datasource)
    end
  end
end
