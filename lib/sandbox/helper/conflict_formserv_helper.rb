# frozen_string_literal: true

module Sandbox::Helper::ConflictFormservHelper
  include Sandbox::Helper::ConflictUtil

  # rubocop:disable Metrics/AbcSize
  def handle_formserv_module_conflict(diff_conflict, resolve_config, module_name, conflict_mapper, diff_field_data = nil)
    set_diff_key_for_field(module_name)
    resolve_config.each do |display_id, column_configs|
      item_id = get_formserv_id(module_name, display_id)
      production_columns = column_configs.select { |k, v| v == 'production' && k != 'fields' }.keys
      sandbox_columns = column_configs.select { |k, v| v == 'sandbox' && k != 'fields' }.keys
      diff_field_data = handle_formserv_field(column_configs[:fields], resolve_config, module_name, diff_conflict, item_id, display_id, conflict_mapper) if column_configs[:fields].present? || module_name == 'department_form' || module_name == 'service_form'
      diff_conflict = handle_formserv_conflict_source(item_id, production_columns, sandbox_columns, diff_conflict, conflict_mapper, display_id, module_name, diff_field_data) if diff_conflict.dig(:conflict, "#{item_id}.txt").present?
    end
    diff_conflict
  end

  # rubocop:disable Metrics/AbcSize
  # rubocop:disable Metrics/PerceivedComplexity
  def handle_formserv_conflict_source(item_id, production_columns, sandbox_columns, diff_conflict, conflict_mapper, display_id, module_name, diff_field_data)
    return diff_conflict unless diff_conflict[:conflict].present?
    if module_name == 'lego/lego_record'
      handle_lego_record_conflict(production_columns, sandbox_columns, diff_conflict, item_id, conflict_mapper)
    else
      handle_formserv_sandbox_data(sandbox_columns, diff_conflict, item_id, conflict_mapper, display_id, module_name) if sandbox_columns.present?
      handle_formserv_prod_data(production_columns, diff_conflict, item_id, conflict_mapper, display_id, module_name) if production_columns.present?
    end
    return diff_conflict if diff_field_data.present?
    if Account.current.v2_prod?
      is_conflict_present = prod_ancestor_same?(diff_conflict[:conflict]["#{item_id}.txt"][:prod_data].deep_dup, diff_conflict[:conflict]["#{item_id}.txt"][:ancestor_data].deep_dup, sandbox_columns) if diff_conflict.dig(:conflict, "#{item_id}.txt").present?
      retain_sandbox_data = conflict_mapper.dig(display_id.to_i, :fields).present? && 'sandbox'.in?(conflict_mapper.dig(display_id.to_i, :fields).values)
    else
      is_conflict_present = prod_ancestor_same?(diff_conflict[:conflict]["#{item_id}.txt"][:prod_data].dup, diff_conflict[:conflict]["#{item_id}.txt"][:ancestor_data].dup, sandbox_columns) if diff_conflict.dig(:conflict, "#{item_id}.txt").present?
    end
    if retain_sandbox_data || sandbox_columns.present?
      diff_conflict[:modified] ||= {}
      diff_conflict[:modified]["#{item_id}.txt"] = diff_conflict[:conflict].delete("#{item_id}.txt")
    else
      diff_conflict[:conflict].delete("#{item_id}.txt") if is_conflict_present.blank? && diff_conflict.dig(:conflict, "#{item_id}.txt").present?
      diff_conflict.delete(:conflict) if diff_conflict[:conflict].blank?
    end
    diff_conflict
  end

  def handle_formserv_sandbox_data(sandbox_columns, diff_conflict, item_id, conflict_mapper, display_id, module_name)
    conflict_data = diff_conflict[:conflict]["#{item_id}.txt"]
    return unless conflict_data.present?
    sandbox_columns.each do |column_name|
      conflict_data[:prod_data][column_name] = conflict_data[:ancestor_data][column_name]
      update_conflict_mapper(module_name, display_id, item_id, column_name, conflict_mapper, 'sandbox')
    end
    if diff_conflict[:modified].present?
      diff_conflict[:modified]["#{item_id}.txt"] = conflict_data
    else
      diff_conflict[:modified] = {"#{item_id}.txt" => conflict_data}
    end
  end

  def handle_formserv_prod_data(production_columns, diff_conflict, item_id, conflict_mapper, display_id, module_name)
    conflict_data = diff_conflict[:conflict]["#{item_id}.txt"]
    return unless conflict_data.present?
    production_columns.each do |column_name|
      conflict_data[:sandbox_data][column_name] = conflict_data[:prod_data][column_name]
      conflict_data[:prod_data][column_name] = conflict_data[:ancestor_data][column_name]
      update_conflict_mapper(module_name, display_id, item_id, column_name, conflict_mapper, 'production')
    end
  end

  def handle_formserv_field(fields_data, resolve_config, module_name, diff_conflict, item_id, display_id, conflict_mapper)
    fields_data = resolve_config if module_name == 'department_form' || module_name == 'service_form'
    if diff_conflict.dig(:conflict, "#{item_id}.txt").present?
      diff_content = diff_conflict[:conflict]["#{item_id}.txt"]
    else
      diff_content = diff_conflict.dig(:modified, "#{item_id}.txt")
    end
    handle_formserv_field_conflict(fields_data, diff_content, display_id, conflict_mapper, module_name) if diff_content
  end

  # rubocop:disable Metrics/AbcSize, Metrics/PerceivedComplexity, Metrics/CyclomaticComplexity, Metrics/MethodLength
  def handle_formserv_field_conflict(fields_data, diff_content, display_id, conflict_mapper, module_name)
    field_ids = []
    fields_data.each do |field_label, sync_data|
      mapper_id = mapper_id(module_name, display_id)
      next if conflict_mapper.dig(mapper_id, :fields, field_label.to_sym)
      production_columns = sync_data.select { |_k, v| v == 'production' }.keys.map { |c| c.to_s }
      sandbox_columns = sync_data.select { |_k, v| v == 'sandbox' }.keys.map { |c| c.to_s }
      field = diff_content[:sandbox_data][:fields].detect { |k| k[diff_key_for_field].eql?(field_label) } if diff_content[:sandbox_data][:fields].present?
      field ||= diff_content[:sandbox_data][:fields].detect { |k| k[:field_options][:content_name] == field_label } if diff_content[:sandbox_data][:fields].present?
      field_id = field[:id] if field
      ancestor_data = diff_content[:ancestor_data][:fields].detect { |k| k[:id] == field_id } if field_id
      if ancestor_data.present?
        field_ids << field_id
        if sandbox_columns.present? && production_columns.present? && module_name.to_sym != :department_form
          prod_data = diff_content[:prod_data][:fields].detect { |k| k[:id] == field_id } if field_id
          diff_content[:sandbox_data][:fields].delete_if { |k| k[:id] == field_id }.first
          field = handle_formserv_field_details_v2(production_columns, field, prod_data)
          diff_content[:sandbox_data][:fields].push(field)
          construct_fields_conflict_mapper_v2(conflict_mapper, 'production', display_id, field_label, module_name, production_columns)
          construct_fields_conflict_mapper_v2(conflict_mapper, 'sandbox', display_id, field_label, module_name, sandbox_columns)
        elsif sandbox_columns.present?
          sync_source = 'sandbox'
          diff_content[:prod_data][:fields].delete_if { |k| k[:id] == field_id }.first
          diff_content[:prod_data][:fields].push(ancestor_data)
        elsif production_columns.present?
          sync_source = 'production'
          add_as_already_handled(field_id, mapper_id, sync_source) if id_based_resolution?(module_name)
          prod_data = diff_content[:prod_data][:fields].detect { |k| k[:id] == field_id }
          diff_content[:prod_data][:fields].delete_if { |k| k[:id] == field_id }.first
          diff_content[:sandbox_data][:fields].delete_if { |k| k[:id] == field_id }.first
          diff_content[:sandbox_data][:fields].push(prod_data)
          diff_content[:prod_data][:fields].push(ancestor_data)
        end
      else
        if Account.current.v2_prod?
          sync_source, field_ids = handle_formserv_dynamic_field_v2(diff_content, field_label, sandbox_columns, field_ids, conflict_mapper, mapper_id)
        else
          sync_source, field_ids = handle_formserv_dynamic_field(diff_content, field_label, sandbox_columns, field_ids, conflict_mapper, mapper_id)
        end
      end
      construct_fields_conflict_mapper(conflict_mapper, sync_source, display_id, field_label, module_name) unless sandbox_columns.present? && production_columns.present?
    end
    return diff_content unless field_ids.present?
    if Account.current.v2_prod?
      prod_ancestor_field_same?(diff_content[:prod_data].deep_dup, diff_content[:ancestor_data].deep_dup, field_ids)
    else
      prod_ancestor_field_same?(diff_content[:prod_data].dup, diff_content[:ancestor_data].dup, field_ids)
    end
  end

  def handle_formserv_field_details_v2(field_columns, field, prod_field)
    field_columns.each do |column_name|
      field[column_name.to_sym] = prod_field[column_name.to_sym]
    end
    field
  end

  def handle_formserv_dynamic_field(diff_content, field_label, sandbox_columns, field_ids, conflict_mapper, mapper_id)
    field = diff_content[:sandbox_data][:fields].detect { |k| k[:fields].present? && k[:fields].detect { |v| v[diff_key_for_field].eql?(field_label) }.present? }
    if !field.present?
      dynamic_field = diff_content[:ancestor_data][:fields].detect { |k| k[:fields].present? && k[:fields].detect { |v| v[diff_key_for_field].eql?(field_label) }.present? }
      parent_field = diff_content[:prod_data][:fields].detect { |k| k[:id] == dynamic_field[:parent_id] } if dynamic_field
      parent_field_label = parent_field[:label] if parent_field
      sync_source = parent_field_label.present? ? conflict_mapper.dig(mapper_id, :fields, parent_field_label.to_sym) : 'production'
    else
      field_ids << field[:id]
      sync_source = handle_dynamic_field_conflict(diff_content, field, field_label, sandbox_columns, sync_source, mapper_id)
    end
    return sync_source, field_ids
  end

  def handle_formserv_dynamic_field_v2(diff_content, field_label, sandbox_columns, field_ids, conflict_mapper, mapper_id)
    return handle_formserv_dynamic_field_util(diff_content[:ancestor_data][:fields], diff_content[:prod_data][:fields], diff_content[:sandbox_data][:fields], field_label, sandbox_columns, field_ids, conflict_mapper, mapper_id)
  end

  def handle_formserv_dynamic_field_util(ancestor_fields_data, prod_fields_data, sandbox_fields_data, field_label, sandbox_columns, field_ids, conflict_mapper, mapper_id, fld_lvl = 1)
    field = sandbox_fields_data.detect { |k| k[:fields].present? && k[:fields].detect { |v| v[diff_key_for_field].eql?(field_label) }.present? }
    if field.blank?
      next_level_field = sandbox_fields_data.detect { |k| k[:fields].present? && k[:fields].detect { |v| v[:fields].present? && v[:fields].detect { |g| g[diff_key_for_field].eql?(field_label) } }.present? }
      return handle_formserv_dynamic_field_util(collect_child_fields_data(ancestor_fields_data), collect_child_fields_data(prod_fields_data), collect_child_fields_data(sandbox_fields_data), field_label, sandbox_columns, field_ids, conflict_mapper, mapper_id, fld_lvl + 1) if next_level_field.present?
      dynamic_field = ancestor_fields_data.detect { |k| k[:fields].present? && k[:fields].detect { |v| v[diff_key_for_field].eql?(field_label) }.present? }
      parent_field = prod_fields_data.detect { |k| k[:id] == dynamic_field[:parent_id] } if dynamic_field
      parent_field_label = parent_field[diff_key_for_field] if parent_field
      sync_source = parent_field_label.present? ? conflict_mapper.dig(mapper_id, :fields, parent_field_label.to_sym) : 'production'
    else
      field_ids << field[:id]
      sync_source = handle_dynamic_field_conflict_util(ancestor_fields_data, prod_fields_data, sandbox_fields_data, field, field_label, sandbox_columns, sync_source, mapper_id, fld_lvl)
    end
    return sync_source, field_ids
  end

  def handle_dynamic_field_conflict_util(ancestor_fields_data, prod_fields_data, sandbox_fields_data, field, field_label, sandbox_columns, sync_source, mapper_id, fld_lvl = 1)
    field_id = field[:id]
    dynamic_fields = sandbox_fields_data.detect { |k| k[:id] == field_id }[:fields]
    dynamic_field_id = dynamic_fields.detect { |v| v[diff_key_for_field].eql?(field_label) }[:id] if dynamic_fields
    ancestor_data_field = ancestor_fields_data.detect { |k| k[:id] == field_id }
    ancestor_data = ancestor_data_field[:fields].detect { |v| v[:id] == dynamic_field_id } if dynamic_field_id && ancestor_data_field.present?
    if ancestor_data.present?
      already_handled_sync_source = already_handled_sync_source?(mapper_id, field_id)
      if already_handled_sync_source.present?
        sync_source = already_handled_sync_source
        add_as_already_handled(dynamic_field_id, mapper_id, sync_source)
      elsif sandbox_columns.present?
        sync_source = 'sandbox'
        prod_fields_data.detect { |k| k[:id] == field[:id] }[:fields].delete_if { |v| v[:id] == dynamic_field_id }.first
        prod_fields_data.detect { |k| k[:id] == field[:id] }[:fields].push(ancestor_data)
      else
        sync_source = 'production'
        add_as_already_handled(dynamic_field_id, mapper_id, sync_source)
        prod_data = prod_fields_data.detect { |k| k[:id] == field[:id] }[:fields].detect { |v| v[:id] == dynamic_field_id }
        prod_fields_data.detect { |k| k[:id] == field[:id] }[:fields].delete_if { |v| v[:id] == dynamic_field_id }.first
        sandbox_fields_data.detect { |k| k[:id] == field[:id] }[:fields].delete_if { |v| v[:id] == dynamic_field_id }.first
        sandbox_fields_data.detect { |k| k[:id] == field[:id] }[:fields].push(prod_data)
        prod_fields_data.detect { |k| k[:id] == field[:id] }[:fields].push(ancestor_data)
      end
    end
    return sync_source
  end

  def collect_child_fields_data(data)
    result = []
    data.each do |k|
      if k[:fields].present?
        k[:fields].each do |v|
          result << v if v[:fields].present?
        end
      end
    end
    result
  end

  def handle_dynamic_field_conflict(diff_content, field, field_label, sandbox_columns, sync_source, mapper_id)
    field_id = field[:id] if field
    dynamic_fields = diff_content[:sandbox_data][:fields].detect { |k| k[:id] == field_id }[:fields] if field
    dynamic_field_id = diff_content[:sandbox_data][:fields].detect { |k| k[:id] == field_id }[:fields].detect { |v| v[diff_key_for_field].eql?(field_label) }[:id] if dynamic_fields
    ancestor_data = diff_content[:ancestor_data][:fields].detect { |k| k[:id] == field_id }[:fields].detect { |v| v[:id] == dynamic_field_id } if dynamic_field_id
    if ancestor_data.present?
      already_handled_sync_source = already_handled_sync_source?(mapper_id, field_id)
      if already_handled_sync_source.present?
        sync_source = already_handled_sync_source
        add_as_already_handled(dynamic_field_id, mapper_id, sync_source)
      elsif sandbox_columns.present?
        sync_source = 'sandbox'
        diff_content[:prod_data][:fields].detect { |k| k[:id] == field[:id] }[:fields].delete_if { |v| v[:id] == dynamic_field_id }.first
        diff_content[:prod_data][:fields].detect { |k| k[:id] == field[:id] }[:fields].push(ancestor_data)
      else
        sync_source = 'production'
        add_as_already_handled(dynamic_field_id, mapper_id, sync_source)
        prod_data = diff_content[:prod_data][:fields].detect { |k| k[:id] == field[:id] }[:fields].detect { |v| v[:id] == dynamic_field_id }
        diff_content[:prod_data][:fields].detect { |k| k[:id] == field[:id] }[:fields].delete_if { |v| v[:id] == dynamic_field_id }.first
        diff_content[:sandbox_data][:fields].detect { |k| k[:id] == field[:id] }[:fields].delete_if { |v| v[:id] == dynamic_field_id }.first
        diff_content[:sandbox_data][:fields].detect { |k| k[:id] == field[:id] }[:fields].push(prod_data)
        diff_content[:sandbox_data][:fields].detect { |k| k[:id] == field[:id] }[:fields].push(ancestor_data)
      end
    end
    return sync_source
  end
  # rubocop:enable Metrics/AbcSize, Metrics/PerceivedComplexity, Metrics/CyclomaticComplexity, Metrics/MethodLength

  # rubocop:disable Metrics/AbcSize
  def handle_formserv_field_diff(diff_field_data, conflict_mapper)
    conflict_mapper.each do |display_id, conflict_data|
      next if !conflict_data[:fields]
      item_id = get_formserv_id('catalog/item', display_id)
      if conflict_data[:fields].first[1] == 'sandbox'
        diff_field_data[:modified] = {} if diff_field_data[:modified].nil?
        diff_field_data[:modified].merge!(diff_field_data[:conflict].select { |k, _v| k.include? item_id.to_s })
        diff_field_data[:conflict].delete_if { |k, _v| k.include? item_id.to_s }
      elsif conflict_data[:fields].first[1] == 'production'
        diff_field_data[:conflict].delete_if { |k, _v| k.include? item_id.to_s }
      end
    end
    diff_field_data.delete(:conflict) if diff_field_data[:conflict].blank?
    return diff_field_data
  end
  # rubocop:enable Metrics/AbcSize

  def handle_lego_record_conflict(production_columns, sandbox_columns, diff_conflict, id, conflict_mapper)
    sync_source = production_columns.present? ? :production : :sandbox
    id = "#{id}.txt"
    if sync_source == :sandbox
      diff_conflict[:modified] ||= {}
      diff_conflict[:conflict][id][:prod_data] = diff_conflict[:conflict][id][:ancestor_data]
      diff_conflict[:modified][id] = diff_conflict[:conflict].delete(id)
    else
      diff_conflict[:conflict].delete(id)
    end
    conflict_mapper[id.to_sym] = sync_source
  end

  def handle_lego_record_conflict_v2(diff_conflict, resolve_config, conflict_mapper)
    diff_conflict[:modified] ||= {}
    resolve_lego_record_conflict_v2(diff_conflict, resolve_config, :conflict, conflict_mapper)
    resolve_lego_record_conflict_v2(diff_conflict, resolve_config, :added, conflict_mapper)
    resolve_lego_record_conflict_v2(diff_conflict, resolve_config, :deleted, conflict_mapper)
    diff_conflict
  end

  def resolve_lego_record_conflict_v2(diff_conflict, resolve_config, operation, conflict_mapper)
    parent_ids = resolve_config.keys
    diff_conflict[operation].each do |key, value|
      parent_id = get_parent_id_from_file(key).to_s
      next unless parent_id.in?(parent_ids)
      sync_source = resolve_config[parent_id].values[0]
      diff_conflict[operation].delete(key) if sync_source.eql?('production') && [OPERATION_ADDED, OPERATION_DELETED].include?(operation)
      diff_conflict[:modified][key] = value if sync_source == 'sandbox' && ![OPERATION_ADDED, OPERATION_DELETED].include?(operation)
      conflict_mapper["#{parent_id}.txt"] ||= {}
      conflict_mapper["#{parent_id}.txt"][Sandbox::ModelConstants::OBJECT_RECORDS_MODEL.underscore] = sync_source
    end
    diff_conflict
  end

  def get_formserv_id(module_name, display_id)
    if module_name == 'catalog/item'
      display_id = Account.current.catalog_items.find_by(display_id: display_id).id
    elsif module_name == 'department_form'
      display_id = Account.current.department_forms.first.id
    elsif module_name == 'service_form'
      display_id = Account.current.send(ui_service_form_name).id
    end
    return display_id
  end

  def construct_fields_conflict_mapper(conflict_mapper, sync_source, display_id, field_label, module_name)
    display_id = mapper_id(module_name, display_id)
    if conflict_mapper[display_id].present? && conflict_mapper[display_id][:fields].present?
      conflict_mapper[display_id][:fields][field_label] = sync_source
    elsif conflict_mapper[display_id].present?
      conflict_mapper[display_id][:fields] = {field_label => sync_source}
    else
      conflict_mapper[display_id] = {fields: {field_label => sync_source}}
    end
  end

  def construct_fields_conflict_mapper_v2(conflict_mapper, sync_source, display_id, field_label, module_name, column_names)
    column_names.each do |column_name|
      display_id = mapper_id(module_name, display_id)
      conflict_mapper[display_id] ||= {}
      conflict_mapper[display_id][:fields] ||= {}
      conflict_mapper[display_id][:fields][field_label] ||= {}
      conflict_mapper[display_id][:fields][field_label][column_name] = sync_source
    end
  end

  def update_conflict_mapper(module_name, display_id, item_id, column_name, conflict_mapper, sync_source)
    if module_name == 'itil/business_object'
      conflict_mapper["#{item_id}.txt".to_sym][column_name] = sync_source
    else
      conflict_mapper[display_id.to_i] ||= {}
      conflict_mapper[display_id.to_i][column_name] = sync_source
    end
  end

  def handle_visibility_diff(diff_data_hash, conflict_mapper)
    diff_data_hash.each do |operation, data|
      data.each do |key, value|
        item_id = get_parent_id_from_file(key.to_s)
        next unless conflict_mapper.key?(item_id.to_i)
        agent_grp_condition = [Catalog::GroupVisibility::GROUP_TYPE[:agent_group], Catalog::GroupVisibility::GROUP_TYPE[:agent_workspace]].include?(value[:group_type]) && conflict_mapper[item_id.to_i][:agent_group_visibility].eql?('production')
        req_grp_condition = Catalog::GroupVisibility::GROUP_TYPE[:requester_group].eql?(value[:group_type]) && conflict_mapper[item_id.to_i][:group_visibility].eql?('production')
        data.delete(key) if agent_grp_condition || req_grp_condition
      end
      diff_data_hash.delete(operation) if diff_data_hash[operation].blank?
    end
  end

  def conflict_count(diff_conflict)
    diff_conflict.keys.count + diff_conflict[:fields].count
  end

  def mapper_id(module_name, display_id)
    case module_name
    when 'itil/business_object'
      "#{display_id}.txt".to_sym
    when 'service_form'
      # Used task module ids, hence same can be used in show diff changes.
      FormService::Constants::FORM_MODULES[ui_service_form_name.gsub('_form', '').to_sym]
    else
      display_id.to_i
    end
  end

  # rubocop:disable Metrics/AbcSize
  def prod_ancestor_field_same?(prod_data, ancestor_data, field_ids)
    prod_data = prod_data[:fields].delete_if { |f| !f[:id].to_s.in?(field_ids) }
    ancestor_data = ancestor_data[:fields].delete_if { |f| !f[:id].to_s.in?(field_ids) }
    prod_data.each { |f| f.delete(:position) }
    ancestor_data.each { |f| f.delete(:position) }
    prod_data = prod_data.sort_by { |field| field[:id] }
    ancestor_data = ancestor_data.sort_by { |field| field[:id] }
    Hashdiff.diff(prod_data, ancestor_data, use_lcs: !Account.current.diff_without_lcs?)
  end

  # rubocop:disable Metrics/AbcSize
  def prod_ancestor_same?(prod_data, ancestor_data, resolved_columns)
    prod_data = prod_data.delete_if { |key| !key.to_s.in?(resolved_columns) }
    ancestor_data = ancestor_data.delete_if { |key| !key.to_s.in?(resolved_columns) }
    Hashdiff.diff(prod_data, ancestor_data, use_lcs: !Account.current.diff_without_lcs?)
  end

  def diff_key_for_field
    @diff_key_for_field
  end

  def set_diff_key_for_field(module_name)
    @diff_key_for_field = id_based_resolution?(module_name) ? :id : :label
  end

  def id_based_resolution?(module_name)
    FORMSERV_ID_BASED_RESOLUTION_MODULES.include?(module_name.to_sym)
  end

  # For dynamic fields, if Level1 is choosen as prod the hash is entirely replaced(ie for L2 & L3 as well)
  # Finding next_level_field with latest label would be nil & handled as prod. But this is needed for id based resolution.
  def add_as_already_handled(field_id, mapper_id, sync_source)
    @already_handled ||= {}
    @already_handled[mapper_id] ||= {}
    @already_handled[mapper_id][field_id] = sync_source
  end

  def already_handled_sync_source?(mapper_id, field_id)
    @already_handled&.dig(mapper_id)&.dig(field_id)
  end
end
