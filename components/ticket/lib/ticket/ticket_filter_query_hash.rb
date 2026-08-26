# frozen_string_literal: true
module Ticket
  class TicketFilterQueryHash < CustomFilterQueryHash
    include Itil::LookupMethods
    include FreshserviceSdk::WorkspaceStrategies::ModuleConfig
    # In the case of custom field, the query hash condition now coming as a ticket field name instead of
    # flexifield name (flexifields.ffs_01) so before saving the ticket filter in the DB we need to convert
    # the query hash in the same format that we are following in v1 so that the apply filter logic won't break.
    #
    # to_system_format method will take care to convert query hash into the system format and below is the sample
    # query hash format which needs to be initialized before calling the to_system_format.
    #
    # sample query hash:
    #
    #  query_hash: [
    #    { "condition": "status", "operator": "is_in", "type": "default", "value": ["2","3","4"] },
    #    { "condition": "requester_id", "operator": "is_in", "type": "default", "value": [{"id": "1", "name": "Support"}, {"id": "2", "name": "Andrea"}] },
    #    { "condition": "responder_id", "operator": "is_in", "type": "default", "value": [ "1", "2"] },
    #    { "condition": "department_id", "operator": "is_in", "type": "default", "value": [ "1","2"] },
    #    { "condition": "fr_due_by", "operator": "due_by_op", "type": "default", "value": [ "1","2"] },
    #    { "condition": "tags", "operator": "is_in", "type": "default", "value": [ "tag1","tag2","tag3"] },
    #    { "condition": "category", "operator": "is", "type": "default", "value": "Hardware" },
    #    { "condition": "sub_category", "operator": "is", "type": "default", "value": "Computer" },
    #    { "condition": "item_category", "operator": "is", "type": "default", "value": "Mac" },
    #    { "condition": "dropdown_one", "operator": "is_in", "type": "custom_field", "value": ["c1","c2"] },
    #    { "condition": "dropdown_two", "operator": "is_in", "type": "custom_field", "value": ["c3","c4"] },
    #    { "condition": "dropdown_three", "operator": "is_in", "type": "custom_field", "value": ["c5","c6"] },
    #    { "condition": "created_at", "operator": "is_greater_than", "type": "default", "value": {"from": "01 Oct, 2020", "to": "27 Jan, 2021"} }
    #  ]
    #
    # system formatted query hash:
    #
    #  {
    #    :query_hash=>
    #      [{"condition"=>"status", "operator"=>"is_in", "value"=>"2,3,4", "ff_name"=>"default"},
    #      {"condition"=>"requester_id", "operator"=>"is_in", "value"=>"1,2", "ff_name"=>"default"},
    #      {"condition"=>"responder_id", "operator"=>"is_in", "value"=>"1,2", "ff_name"=>"default"},
    #      {"condition"=>"department_id_value", "operator"=>"is_in", "value"=>"1,2", "ff_name"=>"default"},
    #      {"condition"=>"frDueBy", "operator"=>"due_by_op", "value"=>"1,2", "ff_name"=>"default"},
    #      {"condition"=>"helpdesk_tags.name", "operator"=>"is_in", "value"=>"tag1,tag2,tag3", "ff_name"=>"default"},
    #      {"condition"=>"category", "operator"=>"is", "value"=>"Hardware", "ff_name"=>"default"},
    #      {"condition"=>"sub_category", "operator"=>"is", "value"=>"Computer", "ff_name"=>"default"},
    #      {"condition"=>"item_category", "operator"=>"is", "value"=>"Mac", "ff_name"=>"default"},
    #      {"condition"=>"flexifields.ffs_01", "operator"=>"is_in", "value"=>"c1,c2", "ff_name"=>"dropdown_one_1"},
    #      {"condition"=>"flexifields.ffs_02", "operator"=>"is_in", "value"=>"c3,c4", "ff_name"=>"dropdown_two_1"},
    #      {"condition"=>"flexifields.ffs_03", "operator"=>"is_in", "value"=>"c5,c6", "ff_name"=>"dropdown_three_1"},
    #      {"condition"=>"created_at", "operator"=>"is_greater_than", "value"=>"01 Oct 2020 - 27 Jan 2021", "ff_name"=>"default"}],
    #    :meta=>
    #      {"requester_id"=>[{"id"=>"1", "name"=>"Support"}, {"id"=>"2", "name"=>"Andrea"}]}
    #  }
    #
    # and to convert system format to response format we need to call the to_json method.
    # for example in the case of default filter - all_tickets
    #
    # system formatted query hash:
    #
    #  :query_hash=>
    #    [
    #      {"condition"=>"spam", "operator"=>"is", "value"=>false},
    #      {"condition"=>"deleted", "operator"=>"is", "value"=>false},
    #      {"condition"=>"created_at", "operator"=>"is_greater_than", "value"=>"six_months"}
    #    ]
    #
    # response query hash:
    #
    #  :query_hash=>
    #    [
    #      {"condition"=>"created_at", "operator"=>"is_greater_than", "value"=>"six_months"}
    #    ]

    private

    def transform_query(query)
      return if deleted_custom_field_or_spam?(query)
      result = query.slice('condition', 'operator', 'ff_name', 'value', 'type', 'datasource', 'evaluate_on', 'nested_fields')
      result = system_format? ? result.except('type') : result.except('ff_name')
      result['value'] = transform_value(query)
      result['nested_fields'] = transform_nested_queries(query) if result['nested_fields'].present?
      # Mobile parameter handling for workspace_id
      # This transformation should only happen for mobile requests
      # If transform_workspace is not available and condition is workspace_id:
      # - For single workspace: operator should be "is" and value should be extracted from array
      # - For multi workspace: operator should be "is_in" and value should be array
      if !!Current.native_mobile? && !transform_workspace && result['condition'] == 'workspace_id' && result['value'].is_a?(Array) && result['value'].count == 1
        result['operator'] = 'is'
        result['value'] = result['value'].first
      end
      return result if skip_transform?(query)
      result.merge!(transform_condition(query))
      if presentable_format?
        is_custom_field = custom_field?(query)
        result['type'] = is_custom_field ? 'custom_field' : 'default'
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

    def support_legacy_operation?(condition_name, is_custom_field)
      (is_custom_field && name_like_nested_field?(condition_name)) ||
        (!is_custom_field && name_like_default_category_field?(condition_name))
    end

    def name_like_default_category_field?(condition_name)
      ApiTicketConstants::DEFAULT_CATEGORY_FIELDS.any? do |field|
        field.to_s.eql?(condition_name)
      end
    end

    def tag_field?(condition_name)
      condition_name.eql?('tags') || condition_name.eql?('helpdesk_tags.name')
    end

    def name_like_nested_field?(condition_name)
      current_context.nested_fields_from_cache.any? do |field|
        ret = Ticket::ApiTicketHelper.display_name(field.name).eql?(condition_name)
        # skip iterating nested fields if already true
        ret || field.nested_ticket_fields.each do |nf|
          ret ||= Ticket::ApiTicketHelper.display_name(nf.name).eql?(condition_name)
        end
        # `each` always returns original object, hence explicitly return ret for `any?`
        ret
      end
    end

    def deleted_custom_field_or_spam?(query)
      return true if TicketFilterConstants.excluded_conditions.include?(query['condition']) && query['type'] != 'custom_field'
      if system_format? && query['type'].eql?('custom_field')
        custom_field_alias_name_map["#{query['condition']}_#{Account.current.id}"].nil?
      elsif presentable_format? && custom_field?(query)
        custom_field_alias_name_map[get_custom_field_name_from_query(query)].nil?
      else
        false
      end
    end

    def skip_transform?(query)
      (presentable_format? && query.key?('type')) || (system_format? && !query.key?('type'))
    end

    def transform_value(query)
      return formatted_created_at(query) if date_time_field?(query)
      system_format? ? transform_value_to_system(query) : transform_value_to_presentable(query)
    end

    def transform_value_to_system(query)
      transform_workspace_id(query) if Account.current.msp_ws_multi_select?
      val = query['value']
      val = val.map { |h| h['id'] } if autocomplete_field?(query) || lookup_field?(query)
      val = convert_comma_to_dollar(val) if custom_or_category_or_tag_field?(query)
      return val if query['condition'].to_s.starts_with?('itil_change_additional_data')
      val.is_a?(Array) ? val.join(',') : val
    end

    def transform_value_to_presentable(query)
      fetch_lookup_field_value
      construct_meta(query) if autocomplete_field?(query) && !itam_fields_to_ignore_for_meta?(query)
      lookup_field_meta(query) if lookup_field?(query)
      val = query['value']
      val = val.is_a?(String) ? val.split(',') : Array(val) if TicketFilterConstants.array_valued_operators.include?(query['operator'])
      custom_or_category_or_tag_field?(query) ? convert_dollar_to_comma(val) : val
    end

    def transform_condition(query)
      if system_format?
        condition_to_system_format(query)
      else
        { 'condition' => (custom_field?(query) ? custom_field_alias(query) : sanitize_condition_param(query['condition'], true)) }
      end
    end

    def sanitize_condition_param(condition, reverse_lookup = false)
      (reverse_lookup ? TicketFilterConstants.rename_conditions_mapping.key(condition) : TicketFilterConstants.rename_conditions_mapping[condition]) || condition
    end

    def condition_to_system_format(query)
      return {} if TicketFilterConstants.excluded_conditions.include?(query['condition']) && query['type'] != 'custom_field'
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

    def custom_field_table_scope?(query)
      TicketFilterConstants.custom_fields_tables_scope_map.any? { |_key, scope| query['condition'].include?(scope) }
    end

    def custom_field_table_scope(ff_name)
      (TicketFilterConstants.custom_fields_tables_scope_map.find { |col, _scope| custom_field_alias_name_map[ff_name].match /^#{col}/ } || [])[1]
    end

    def custom_field?(query)
      return query['type'].eql?('custom_field') if system_format?
      return false if query['ff_name'] == 'default'
      custom_field_table_scope?(query)
    end

    def date_time_field?(query)
      return unless %w(is_greater_than is_in_the_range on).include?(query['operator'])
      if custom_field?(query)
        field_col_name = get_custom_field_column(query)
        return if field_col_name.blank?
        field_col_name.include?('ff_date') || field_col_name.include?('gf_date')
      else
        %w(created_at planned_start_date planned_end_date closed_date resolved_date updated_at due_by_date fr_due_by_date).include?(query['condition'])
      end
    end

    def transform_workspace_id(query)
      return unless query['condition'].eql?('workspace_id') && (query['value'].is_a?(String) || query['value'].is_a?(Integer) || query['value'].is_a?(Array))
      return if query['value'].is_a?(Array) && query['value'].any? { |val| val.is_a?(Hash) || val.is_a?(ActionController::Parameters) }
      Rails.logger.info "[TICKET FILTER QUERY HASH]Transforming workspace id to new format: #{query['value']}"
      query['operator'] = 'is_in'
      query['value'] = query['value'].is_a?(Array) ? query['value'] : query['value'].to_s.split(',')
      query['value'] = query['value'].each_with_object([]) { |val, arr| arr << { 'id' => val } }
    end

    def autocomplete_field?(query)
      default_filter_field?(query) && TicketFilterConstants.autocomplete_fields.include?(query['condition'])
    end

    def itam_fields_to_ignore_for_meta?(query)
      if Account.current.itam_powered_from_device42?
        default_filter_field?(query) && TicketFilterConstants.itam_fields_to_ignore.include?(query['condition'])
      else
        false
      end
    end

    def default_filter_field?(query)
      query['type'].eql?('default') || query['ff_name'].eql?('default')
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

    def get_custom_field_name_from_query(query)
      name = query['ff_name']
      if name.blank?
        table_scope_regex = TicketFilterConstants.custom_fields_tables_scope_map.values.join('|')
        ff_name = query['condition'].gsub(/#{table_scope_regex}/, '')
        name = custom_field_name_alias_map[ff_name]
      end
      name
    end

    def get_custom_field_column(query)
      if system_format? && query['type'].eql?('custom_field')
        ff_name = "#{query['condition']}_#{Account.current.id}"
        custom_field_alias_name_map[ff_name]
      else
        custom_field_alias_name_map[get_custom_field_name_from_query(query)]
      end
    end

    def construct_meta(query)
      query_condition = sanitize_condition_param(query['condition'], true)
      condition_name = query_condition.eql?("created_by") ? query_condition : query['condition']
      # Explicitly converting value to string as workspace_id can be integer while constructing meta
      values = query['value'].to_s.split(',')
      values.delete('-1') # Unassigned filter value
      meta[query_condition] = safe_send("#{condition_name}_meta", values)
    end

    def requester_id_meta(ids)
      @model_name = :associated_users
      scope = Account.current.all_users.includes([:member_workspaces]).name_only.select(:deleted).where(id: ids)
      scope = scope.where(workspace_users: { workspace_id: permissible_workspace_ids }) if Account.current.msp_account_with_client_acl?
      UserBlueprint.render_as_hash(scope, view: :autocomplete, include_workspace: local?)
    end
    alias_method :created_by_meta, :requester_id_meta

    def department_id_value_meta(ids)
      @model_name = :departments
      scope = Account.current.departments.includes(:workspace).where(id: ids)
      scope = scope.where(workspace_id: permissible_workspace_ids) if Account.current.msp_account_with_client_acl?
      Itil::DepartmentBlueprint.render_as_hash(scope, view: :autocomplete, include_workspace: local?)
    end
    alias_method :requester_department_ids_meta, :department_id_value_meta

    def requester_requester_group_ids_meta(ids)
      @model_name = :requester_groups
      scope = Account.current.requester_groups.select(:id, :name, :workspace_id).includes(:workspace).where(id: ids)
      scope = scope.where(workspace_id: permissible_workspace_ids) if Account.current.msp_account_with_client_acl?
      Itil::RequesterGroupBlueprint.render_as_hash(scope, view: :autocomplete, include_workspace: local?)
    end

    def requester_location_id_meta(ids)
      @model_name = :cmdb_locations
      scope = Account.current.cmdb_locations.includes(:workspace).where(id: ids)
      scope = scope.where(workspace_id: permissible_workspace_ids) if Account.current.msp_account_with_client_acl?
      Cmdb::LocationBlueprint.render_as_hash(scope, view: :autocomplete, include_workspace: local?)
    end

    def workspace_id_meta(ids)
      ids = ids.map(&:to_i)
      ids &= permissible_workspace_ids if Account.current.msp_client_acl?
      WorkspaceBlueprint.render_as_hash(Account.current.workspaces_from_cache.where(display_id: ids).limit(Ticket::TicketFilterQueryHashValidation::MAX_USER_NEW_LIMIT), view: :autocomplete)
    end

    def associated_assets_meta(ids)
      Asset::ConfigItemBlueprint.render_as_hash(Account.current.config_items.select(:id, :name, :display_id).where(id: ids), view: :search)
    end
    alias_method :impacted_services_meta, :associated_assets_meta

    def catalog_item_ids_meta(ids)
      filtered_items = Account.current.catalog_items.select(:id, :name).where(id: ids)
      Catalog::MultiLingual::ItemTranslation.load_translations_excluding_fields(items: filtered_items)
      Catalog::ItemBlueprint.render_as_hash(filtered_items, view: :catalog_item_filter)
    end

    def permissible_workspace_ids
      @permissible_workspace_ids ||= User.current.user_workspaces(:manage_tickets).map(&:display_id)
    end

    def custom_field_alias(query)
      Ticket::ApiTicketHelper.display_name(get_custom_field_name_from_query(query))
    end

    # mapping like {ticket_custom_field_name: table_col_name} -> {dropdownbox_1: ffs_01}
    def custom_field_alias_name_map
      @alias_name_map ||= begin
        # custom dropdown (table: flexifields)
        alias_name_map = current_context.flexifields_with_ticket_fields_from_cache.each_with_object({}) { |f, h| h["#{f.flexifield_alias}"] = f.flexifield_name }
        # custom lookup (table: helpdesk_ticket_additional_data)
        current_context.memoized_ticket_lookup_fields.values.each_with_object(alias_name_map) { |f, h| h["#{f.name}"] = f.prefered_ff_col }
        current_context.ticket_multi_select_fields_from_cache.merge(current_context.memoized_ticket_multi_lookup_fields).values.each_with_object(alias_name_map) { |f, h| h["#{f.name}"] = f.prefered_ff_col }
        current_context.all_ticket_fields_from_cache.each_with_object(alias_name_map) { |f, h| h["#{f.name}"] = f.prefered_ff_col if f.global_field? && !f.is_default_field? }
      end
    end

    # mapping like {table_col_name: ticket_custom_field_name} -> {ffs_01: dropdownbox_1}
    def custom_field_name_alias_map
      @name_alias_map ||= custom_field_alias_name_map.invert
    end

    def custom_or_category_or_tag_field?(query)
      custom_field?(query) || name_like_default_category_field?(query['condition']) || tag_field?(query['condition'])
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

    def fetch_datasource_map(queries)
      queries.each_with_object({}) do |data, hsh|
        next if data['datasource'].blank?
        datasource = LookupFields::Constants::DATA_SOURCE_CLASSES[data['datasource']]
        datasource ||= data['datasource'].to_s.split('_').last if Account.current.ticket_custom_lookup?
        hsh[datasource] ||= []
        hsh[datasource].concat(data['value'].split(','))
      end
    end

    def get_source_values(query, source, is_local = false)
      values = query['value'].split(',')
      meta[sanitize_condition_param(query['condition'], true)] = @datasource_values[source].select do |val|
        if values.include?(val[:id].to_s)
          val['datasource'] = query['datasource']
          workspace_id = val.delete(:workspace_id)
          val['workspace'] = build_workspace_object(workspace_id) if Account.current.msp_ws_multi_select? && is_local
          val
        end
      end
    end

    def lookup_field?(query)
      query['datasource'].present?
    end

    def lookup_field_meta(query)
      datasource = LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[query['datasource']]&.to_sym
      @model_name = WorkspaceStrategies::Helpers::TicketField.fetch('data_source_by_model')[query['datasource']]
      datasource ||= query['datasource'].split('_').last if Account.current.ticket_custom_lookup?
      get_source_values(query, datasource, local?)
    end

    def mod
      @model_name
    end
  end
end
