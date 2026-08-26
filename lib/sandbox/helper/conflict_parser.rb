# frozen_string_literal: true
module Sandbox::Helper::ConflictParser
  include Sandbox::Helper::ConflictUtil
  def parse_conflict_data(conflict_data)
    parsed_data = {dependent: {}, parent: {}}
    conflict_data.each do |sync_source, data|
      data.each do |row|
        row_split = row.split(',')
        module_type = row_split[0].to_sym
        module_name = row_split[1]
        module_column = row_split[3].parameterize('_').to_sym if row_split[3].present?
        module_column = COLUMN_NAME[module_column] if COLUMN_NAME.key?(module_column)
        handle_dependency_data(row_split, module_name, module_column, sync_source, parsed_data) if module_type == :dependent
        module_name = PARENT_MOD[module_name] if module_name.in?(PARENT_MOD)
        format_parsed_data(:parent, module_name, row_split[2], module_column, sync_source, parsed_data, row_split)
      end
    end
    parsed_data.present? ? delete_empty_key(parsed_data) : parsed_data
  end

  def format_parsed_data(module_type, module_name, module_key, module_column, sync_source, parsed_data, row_split)
    if FORMSERV_MODULES.include?(module_name) && module_column == :fields
      parsed_data = construct_parsed_formserv_data(module_type, module_name, module_key, module_column, sync_source, parsed_data, row_split)
    else
      parsed_data = construct_parsed_data(module_type, module_name, module_key, module_column, sync_source, parsed_data)
    end
    parsed_data
  end

  # for tables like sla policies we have dependency on sla details,
  # In ui we just show change has been done with respect to sla policy,
  # Hence we need to add each just data as conflict
  def handle_dependency_data(row_split, module_name, module_column, sync_source, parsed_data)
    module_type = :dependent
    row_split_len = row_split.length
    row_split[4..row_split_len].each do |dep_id|
      module_key = "#{row_split[2].strip}_#{dep_id.strip}"
      if FORMSERV_MODULES.include?(module_name) && module_column == :fields
        parsed_data = construct_parsed_formserv_data(module_type, module_name, module_key, module_column, sync_source, parsed_data, row_split)
      else
        parsed_data = construct_parsed_data(module_type, module_name, module_key, module_column, sync_source, parsed_data)
      end
    end
    parsed_data
  end

  def construct_parsed_data(module_type, module_name, module_key, module_column, sync_source, parsed_data)
    if parsed_data[module_type][module_name].present?
      if parsed_data[module_type][module_name][module_key].present?
        parsed_data[module_type][module_name][module_key][module_column] = sync_source
      else
        parsed_data[module_type][module_name][module_key] = {module_column => sync_source }
      end
    else
      parsed_data[module_type][module_name] = {module_key => {module_column => sync_source }}
    end
    parsed_data
  end

  # rubocop:disable Metrics/AbcSize
  def construct_parsed_formserv_data(module_type, module_name, module_key, module_column, sync_source, parsed_data, row_split)
    field_label = row_split[4]
    changed_field_option = row_split[5].strip
    if parsed_data[module_type][module_name].present?
      if parsed_data[module_type][module_name][module_key].present?
        parsed_data[module_type][module_name] = construct_parsed_data(module_key, module_column, field_label, changed_field_option, sync_source, parsed_data[module_type][module_name])
      else
        parsed_data[module_type][module_name][module_key] = {module_column => {field_label => {changed_field_option => sync_source} } }
      end
    else
      parsed_data[module_type][module_name] = {module_key => {module_column => {field_label => {changed_field_option => sync_source} } }}
    end
    parsed_data
  end
  # rubocop:enable Metrics/AbcSize
end
