# frozen_string_literal: true
module Itil
  class ItilFilterQueryHash < CustomFilterQueryHash
    AUTOCOMPLETE_FIELDS = %w[requester_id]
    ALLOWED_QUERY_KEYS = %w(condition operator ff_name value type datasource evaluate_on nested_fields).freeze
    DATE_TIME_OPERATORS = %w(is_greater_than is_in_the_range on).freeze
    DATE_TIME_CONDITIONS = %w(created_at planned_start_date planned_end_date updated_at due_by_date).freeze

    private

    def transform_query(query)
      return if deleted_custom_field_or_spam?(query)
      result = query.slice(*ALLOWED_QUERY_KEYS)
      result = system_format? ? result.except('type') : result.except('ff_name')
      result['value'] = transform_value(query)
      result['nested_fields'] = transform_nested_queries(query) if result['nested_fields'].present?
      return result if skip_transform?(query)
      result.merge!(transform_condition(query))
      if presentable_format?
        is_custom_field = custom_field?(query)
        result['type'] = is_custom_field ? 'custom_field' : 'default'
        result['operator'] = 'is_in' if result['operator'].eql?('is_not_provided')
        # legacy UI case - when switching from legacy to ember table, dependent fields values are not loading
        # bcoz of in the legacy UI the dependent field's dropdown is a single select dropdown but we are passing operator 'is_in' while creating the filter instead of 'is' operator.
        # so added the check to handle the use case and it can be cleaned up as part of FS-53601
        # Added not advanced check as in advanced filters we support is_in operator for nested fields
        if !advanced && result['operator'] == 'is_in' && support_legacy_operation?(result['condition'], is_custom_field)
          result['operator'] = 'is'
          result['value'] = result['value'].first
        end
      end
      result
    end

    def deleted_custom_field_or_spam?(query)
      if system_format? && query['type'].eql?('custom_field')
        custom_field_alias_name_map["#{query['condition']}_#{Account.current.id}"].nil?
      elsif presentable_format? && custom_field?(query)
        custom_field_alias_name_map[get_custom_field_name_from_query(query)].nil?
      else
        false
      end
    end

    def custom_field?(query)
      return query['type'].eql?('custom_field') if system_format?
      return false if query['ff_name'] == 'default'
      custom_field_table_scope?(query)
    end

    def name_like_default_category_field?(condition_name)
      ::Ticket::ApiTicketConstants::DEFAULT_CATEGORY_FIELDS.any? do |field|
        field.to_s.eql?(condition_name)
      end
    end

    def transform_value(query)
      return formatted_created_at(query) if date_time_field?(query)
      system_format? ? transform_value_to_system(query) : transform_value_to_presentable(query)
    end

    def formatted_created_at(query)
      if system_format?
        ParamsHelper.hash_like?(query['value']) ? system_created_at(query) : query['value']
      else
        return query['value'] unless query['value'].include?(' - ')
        from, to = query['value'].split(' - ')
        { from: format_time(from), to: format_time(to) }
      end
    end

    def system_created_at(query)
      "#{format_time(query['value']['from'])} - #{format_time(query['value']['to'])}"
    end

    def format_time(time)
      time = Time.zone.parse(time)
      system_format? ? time.strftime('%d %b %Y') : time.iso8601
    end

    def date_time_field?(query)
      return unless DATE_TIME_OPERATORS.include?(query['operator'])
      if custom_field?(query)
        field_col_name = get_custom_field_column(query)
        return if field_col_name.blank?
        field_col_name.include?('datetime_') || field_col_name.include?('gf_date')
      else
        DATE_TIME_CONDITIONS.include?(query['condition'])
      end
    end

    def custom_field_alias(query)
      ::Ticket::ApiTicketHelper.display_name(get_custom_field_name_from_query(query))
    end

    def get_custom_field_column(query)
      if system_format? && query['type'].eql?('custom_field')
        ff_name = "#{query['condition']}_#{Account.current.id}"
        custom_field_alias_name_map[ff_name]
      else
        custom_field_alias_name_map[get_custom_field_name_from_query(query)]
      end
    end

    # mapping like {problem_custom_field_name: column_name} -> {dropdownbox_1: string_pr_01}
    def custom_field_alias_name_map
      @alias_name_map ||= ff_entries.each_with_object({}) do |field, result|
        next if field.column_name.blank?
        result[field.name] = field.column_name
        field.nested_fields.each { |nf| result[nf.name] = nf.column_name } if field.nested_field?
      end
    end

    # mapping like {table_col_name: problem_custom_field_name} -> {string_pr_01: dropdownbox_1}
    def custom_field_name_alias_map
      @name_alias_map ||= custom_field_alias_name_map.invert
    end

    def convert_comma_to_dollar(value)
      convert_to(value, ',', '$$$')
    end

    def convert_dollar_to_comma(value)
      convert_to(value, '$$$', ',')
    end

    def convert_to(value, pattern, replacement)
      if value.is_a?(String)
        value.gsub(pattern, replacement)
      elsif value.is_a?(Array) && value[0].is_a?(String)
        value.map { |val| val.gsub(pattern, replacement) }
      else
        value
      end
    end

    def construct_meta(query)
      values = query['value'].split(',')
      values.delete('-1') # Unassigned filter value
      meta[sanitize_condition_param(query['condition'], true)] = safe_send("#{query['condition']}_meta", values)
    end

    def requester_id_meta(ids)
      UserBlueprint.render_as_hash(Account.current.all_users.name_only.select(:deleted).where(id: ids), view: :requester_ticket_filter)
    end

    def department_id_value_meta(ids)
      ids.delete('-1') # department table id column is unsigned
      Itil::DepartmentBlueprint.render_as_hash(Account.current.departments.where(id: ids), view: :basic)
    end
    alias_method :department_id_meta, :department_id_value_meta
    alias_method :requester_dept_ids_meta, :department_id_value_meta

    def requester_requester_group_ids_meta(ids)
      Itil::RequesterGroupBlueprint.render_as_hash(Account.current.requester_groups.select(:id, :name).where(id: ids), view: :basic)
    end

    def associated_assets_meta(ids)
      Asset::ConfigItemBlueprint.render_as_hash(Account.current.config_items.select(:id, :name, :display_id).where(id: ids), view: :search)
    end
    alias_method :services_meta, :associated_assets_meta

    def skip_transform?(query)
      (presentable_format? && query.key?('type')) || (system_format? && !query.key?('type'))
    end

    def transform_condition(query)
      if system_format?
        condition_to_system_format(query)
      else
        { 'condition' => (custom_field?(query) ? custom_field_alias(query) : sanitize_condition_param(query['condition'], true)) }
      end
    end

    def custom_or_category_field?(query)
      custom_field?(query) || name_like_default_category_field?(query['condition'])
    end

    def support_legacy_operation?(condition_name, is_custom_field)
      (is_custom_field && name_like_nested_field?(condition_name)) ||
        (!is_custom_field && name_like_default_category_field?(condition_name))
    end

    def name_like_nested_field?(condition_name)
      current_context_nested_fields.any? do |field|
        ret = ::Ticket::ApiTicketHelper.display_name(field.name).eql?(condition_name)
        # skip iterating nested fields if already true
        ret || field.nested_fields.each do |nf|
          ret ||= ::Ticket::ApiTicketHelper.display_name(nf.name).eql?(condition_name)
        end
        # `each` always returns original object, hence explicitly return ret for `any?`
        ret
      end
    end
  end
end
