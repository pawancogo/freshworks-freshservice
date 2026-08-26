# frozen_string_literal: true

module Itil::LookupMethods
  include LookupFields::HandlerMethods
  include LookupFields::Constants

  ENTITY_CLS = {'ticket' => 'Helpdesk::Ticket'}
  LOOKUP_FIELD_TYPES = %w(custom_lookup custom_multi_lookup)

  # below method is used to populate data in form templates/scheduler ticket page.
  def lookup_field_values(field, field_data, multi_drop = false)
    values_list = field.bo_lookup? ? bo_source_values(field.bo_id, field_data) : LookupFields::ViewHandler.get_datasource_value(field.data_source, field_data)
    return {id: field_data, value: values_list } unless multi_drop
    resolved_data = []
    values_list.each_with_object([]) do |value, _arr|
      resolved_data << {id: value[0], value: value[1]}
    end
    return resolved_data
  end

  # below methods is used to retrieve lookup field values.
  def lookup_field_data(fetch_type = nil)
    lf_field_data = {}
    empty_lookup_field_values
    workspace.safe_send("memoized_#{module_type}_lookup_fields").each do |field_name, field|
      lf_value = preloaded_data.present? ? retrieve_preloaded_data(field, preloaded_data) : retrieve_lookup_field_values(field_name)
      fetch_type = :value if fetch_type == :value_as_str
      if fetch_type.eql?(:ember_field)
        lf_value[:name] = lf_value.delete(:value) if field.lookup_location_field? && lf_value&.key?(:value)
        lf_field_data[field_name] = lf_value
      else
        lf_field_data[field_name] = fetch_lookup_data(fetch_type, lf_value)
      end
    end
    lf_field_data
  end

  def active_ticket_lookup_fields_data(fetch_type = nil, global_context = false, list_view: false, selected_columns: [])
    lf_field_data = {}
    empty_lookup_field_values
    current_context = global_context ? account.global_workspace_from_cache : workspace
    current_context.memoized_ticket_lookup_fields(exclude_archived: true).each do |field_name, field|
      next if list_view && !selected_columns.include?(field_name)
      lf_value = preloaded_data.present? ? retrieve_preloaded_data(field, preloaded_data) : retrieve_lookup_field_values(field_name)
      fetch_type = :value if fetch_type == :value_as_str
      if fetch_type.eql?(:ember_field)
        lf_value[:name] = lf_value.delete(:value) if field.lookup_location_field? && lf_value&.key?(:value)
        lf_field_data[field_name] = lf_value
      else
        lf_field_data[field_name] = fetch_lookup_data(fetch_type, lf_value)
      end
    end
    lf_field_data
  end

  def fetch_lookup_data(fetch_type, lf_value)
    return lf_value[fetch_type] if (fetch_type && fetch_type != :mobile) && lf_value
    return lf_value
  end

  def retrieve_lookup_field_values(field_name)
    return nil unless additional_data
    memoized_lookup_values.empty? # this will return lookup field and values hash
    @lookup_field_values[field_name]
  end
  # above methods is used to retrieve lookup field values.

  def memoized_lookup_values # this is used for search as well.
    @lookup_field_values ||= begin
      datasource_value_hash = {}
      bo_value_hash = {}
      # TODO: Change lookup values - Naren
      workspace.safe_send("memoized_#{module_type}_lookup_fields").values.each do |field|
        field_value = additional_data&.safe_send(field.prefered_ff_col)
        field_value = -1 if RequestStore.store[:search_results].present? && field_value.blank?
        if Account.current.custom_lookup_supported_for?(module_type) && field.bo_lookup?
          datasource = field.bo_id
          bo_value_hash[datasource] ||= {}
          bo_value_hash[datasource][field.name] = field_value if field_value
        else
          datasource = LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[field.data_source]
          datasource_value_hash[datasource] ||= {}
          datasource_value_hash[datasource][field.name] = field_value if field_value
        end
      end
      @lookup_field_values = get_source_values(datasource_value_hash)
      @lookup_field_values.merge!(bo_values(bo_value_hash)) if Account.current.custom_lookup_supported_for?(module_type) && bo_value_hash.present?
      @lookup_field_values
    end
  end

  def lookup_fields(value)
    property = verify_lf_name(value[:name]) ? value[:name] : value.dig(:column_name)
    additional_data&.safe_send(property) if property
  end

  def update_to_lf=(values)
    safe_send('lookup_fields=', {values[:name] => values[:value]})
  end

  # below method is set lookup field value in db.
  def lookup_fields=(values)
    modified_values = values.reject { |_key, value| value.to_s.empty? }
    safe_send("build_#{module_type}_additional_data") if modified_values.present? && !additional_data
    @lookup_field_values = nil
    values.each do |name, value|
      field = workspace.safe_send("memoized_#{module_type}_lookup_fields").values.detect { |field| field.prefered_ff_col == name || field.name == name }
      additional_data.safe_send("#{field.prefered_ff_col}=", value) if field && additional_data
    end
  end

  def lookup_field_central_changes(field, field_data)
    # data_source_values for custom multi-lookup/custom lookup data_source_values - {'5' = [{field and values}]}
    @lookup_field_changes ||= []
    @data_source_values ||= {}
    @data_source_values[field.data_source] ||= []
    datasource_cls = field.bo_lookup? ? "co_#{field.bo_id}" : LookupFields::Constants::DATA_SOURCE_CLASSES[field.data_source]
    field_changes = { id: field.id, name: field.label, old_value: field_data.first, new_value: field_data.last, datasource: field.data_source, column_name: field.prefered_ff_col, datasource_cls: datasource_cls }
    field_changes.merge!(deleted_ids: (field_data.first - field_data.last)) if field_data.first.is_a?(Array)
    @data_source_values[field.data_source].push(field_data)
    @lookup_field_changes.push(field_changes)
  end

  def lookup_values_central
    # @data_source_values resolved values for model changes; data_source_values - {'User' = [{field and resolved values}]}
    @data_source_values.keys.each do |source_val|
      arr_val = Array(@data_source_values[source_val]).flatten.compact
      if Account.current.custom_lookup_supported_for?(module_type) && bo_lookup_datasource?(source_val)
        bo_id = bo_id_from_datasource(source_val)
        datasource_cls = "co_#{bo_id}"
        @data_source_values[datasource_cls] ||= {}
        bo_values = LookupFields::ViewHandler.bo_value(bo_id, arr_val)
        if bo_values.present?
          @data_source_values[datasource_cls].update(bo_values.map { |bo_hash| [bo_hash[:id], bo_hash[:value]] }.to_h)
        else
          Rails.logger.info("No bo_values found for bo_id: #{bo_id}, arr_val: #{arr_val.inspect}")
        end
      else
        datasource_cls = LookupFields::Constants::DATA_SOURCE_CLASSES[source_val.to_i]
        @data_source_values[datasource_cls] ||= {}
        @data_source_values[datasource_cls].update(LookupFields::ViewHandler.get_datasource_value(source_val, arr_val).to_h)
      end
    end
    @data_source_values
  end

  def lookup_field_values_central(mod)
    # custom multi/single lookup resolved values for model changes, to avoid re-querying the datasource values.
    data_source_mapping = lookup_values_central
    @lookup_field_changes.each do |args|
      push_lookup_changes_for_central(args, mod, data_source_mapping)
    end
    @central_changes[:custom_fields] ||= []
    @central_changes[:custom_fields].concat(@lookup_field_changes) if @lookup_field_changes.present?
  end

  def push_lookup_changes_for_central(args, mod, data_source_mapping)
    datasource_cls = args.dig(:datasource_cls)

    old_value = retreive_lookup_field_values(args[:old_value], datasource_cls, data_source_mapping)
    new_value = retreive_lookup_field_values(args[:new_value], datasource_cls, data_source_mapping)
    args[:value] = [old_value, new_value]

      old_value_hash = args[:old_value].is_a?(Array) ? Enrichment::Constant::DONT_CARE_VALUE : construct_lookup_value_hash(args[:old_value], datasource_cls, data_source_mapping)
      new_value_hash = construct_lookup_value_hash(args[:new_value], datasource_cls, data_source_mapping)
      args[:value_hash] = [old_value_hash, new_value_hash]
      args[:nullified] = true if args[:new_value].blank?

    args.delete(:old_value)
    args.delete(:new_value)
    args.delete(:datasource_cls)
    col = args.delete(:column_name)
    @central_changes[:custom_field_changes].merge!(col => args) if mod.eql?('change')
  end

  def ticket_additional_data_changed?
    @model_changes.present? && @model_changes.key?(:additional_data_changes)
  end

  def all_lookup_field_data
    lkp_hsh = {}
    lkp_hsh = additional_data.as_json(root: false).compact if additional_data.present?
    multiselect_data = multi_select_values&.multi_dropdown_data
    return lkp_hsh if multiselect_data.blank?
    lkp_hsh.merge(multiselect_data)
  end

  def resolve_datasource_values(datasource_map, lookup_hash)
    # {'User' => [user_source_value], 'Cmdb::Location' => [location_value]}
    datasource_map.each do |source_cls, values|
      @lookup_values = nil
      if LookupFields::Constants::DATA_SOURCE_CLASSES.value?(source_cls)
        LookupFields::Constants::DATA_SOURCES.each do |datasource|
          next if datasource[0].in?(ASSET_TYPE_FIELD_SUPPORTED_DATA_SOURCES)
          next unless datasource[3] == source_cls
          source_id = datasource[0]
          query_src_id = LookupFields::Constants::USER_LOOKUP_DATASOURCES.include?(datasource[0]) ? LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users] : datasource[0]
          @lookup_values ||= (LookupFields::ViewHandler.get_datasource_value_with_ws(query_src_id, values)&.map { |val| { id: val[0], value: val[1], workspace_id: val[2] } } || {})
          source_name = LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[source_id]
          lookup_hash[source_name] = @lookup_values
        end
      else
        @lookup_values ||= get_paginated_co_values(source_cls, values)
        lookup_hash[source_cls] = @lookup_values || {}
      end
    end
  end

  private

  def get_paginated_co_values(source_cls, values)
    bo_values = []
    values.each_slice(Itil::BusinessObject::BoConstants::RECORD_PAGE_COUNT) do |batch|
      paginated_co_values = LookupFields::ViewHandler.bo_value(source_cls, batch)
      bo_values += paginated_co_values unless paginated_co_values.nil?
    end
    bo_values
  end

  # update lookup field values to nil when additional data changes
  # to clear memoized values
  def empty_lookup_field_values
    @lookup_field_values = nil if additional_data && additional_data.changed?
  end

  def retrieve_preloaded_data(field, preloaded_values)
    field_value = additional_data&.safe_send(field.prefered_ff_col)
    return if field_value.blank?
    datasource = field.bo_lookup? ? field.bo_id : DATA_SOURCES_TOKEN_BY_KEY[field.data_source]
    preloaded_values[datasource].select { |data|  data[:id] == field_value }[0] if preloaded_values[datasource]
  end

  def verify_lf_name(column_name)
    column_name.starts_with?(Import::CustomField::LF_VIR_COL_PREFIX) || column_name.starts_with?(Import::CustomField::GF_LF_VIR_COL_PREFIX)
  end

  def construct_lookup_value_hash(value, datasource_cls, data_source_mapping)
    # location lookup field is treated like autocomplete field in ui, hence key is sent as name
    key = datasource_cls.eql?('Cmdb::Location') ? 'name' : 'value'
    if value.is_a?(Array)
      value.map { |val| { id: val, key.to_sym => data_source_mapping.dig(datasource_cls, val) } }
    else
      value ? { id: value, key.to_sym => data_source_mapping.dig(datasource_cls, value) } : Enrichment::Constant::NONE
    end
  end

  def retreive_lookup_field_values(value, datasource_cls, data_source_mapping)
    if value.is_a?(Array)
      value.map { |val| data_source_mapping.dig(datasource_cls, val) }
    else
      data_source_mapping.dig(datasource_cls, value) || Enrichment::Constant::NONE
    end
  end
end
