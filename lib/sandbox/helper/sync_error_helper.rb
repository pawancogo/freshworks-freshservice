# frozen_string_literal: true

module Sandbox::Helper::SyncErrorHelper
  include Sandbox::Constants

  # This file will be handling sync error cases
  # sync error means same workflow has been published at both end and hence pk id and parent id are different
  # hence its not possible to sync the data in straight forward manner and nor its coming as straight forward conflict.
  def handle_sync_error(diff_data, id, sync_source, conflict_mapper, module_name)
    sync_source = 'production' if invalid_draft_update?(diff_data, module_name, id)
    if sync_source == 'production'
      diff_data[module_name] = sync_source_production(diff_data[module_name], id, conflict_mapper, module_name)
    else
      sync_source_sandbox(diff_data, id, conflict_mapper, module_name)
    end
  end

  private

  def invalid_draft_update?(diff_data, module_name, id)
    handler_class = get_conflict_handler_class(module_name)
    klass = Sandbox::Conflict.const_get("#{handler_class}SyncError").new
    klass.invalid_config_update(diff_data[module_name], id)
  end

  def sync_source_sandbox(diff_data, id, conflict_mapper, module_name)
    return diff_data unless diff_data.dig(module_name, :sync_error, "#{id}.txt").present?
    diff_data[module_name][:sync_error]["#{id}.txt"][:data].each do |key, value|
      resolve_sync_error(diff_data, module_name, id, key, value)
    end
    diff_data[module_name] = sync_source_production(diff_data[module_name], id, conflict_mapper, module_name)
    conflict_mapper["#{id}.txt".to_sym][:sync_error] = 'sandbox'
    diff_data
  end

  def sync_source_production(module_diff, id, conflict_mapper, module_name)
    return module_diff unless module_diff.dig(:sync_error, "#{id}.txt").present?
    module_diff[:sync_error].delete("#{id}.txt")
    module_diff.delete(:sync_error) unless module_diff[:sync_error].present?
    conflict_mapper["#{id}.txt".to_sym][:sync_error] = 'production'
    module_diff
  end

  def resolve_sync_error(diff_data, module_name, id, key, value)
    diff_data[key] ||= {}
    diff_data[key][OPERATION_RESOLVED_SYNC_ERROR] ||= {}
    diff_data[key][OPERATION_MODIFIED] ||= {}
    if key == module_name
      module_id = "#{id}.txt"
      handler_class = get_conflict_handler_class(module_name)
      klass = Sandbox::Conflict.const_get("#{handler_class}SyncError").new
      parent_id = value[:parent_id] || id
      diff_data, draft_case = klass.append_delete_data(diff_data, module_name, parent_id)
      if draft_case && !value.key?(:id)
        diff_data[key][OPERATION_MODIFIED][module_id] = value
      else
        diff_data[key][OPERATION_RESOLVED_SYNC_ERROR][module_id] = value
      end
    else
      resolve_dep_sync_error(diff_data, key, id, value)
    end
    diff_data
  end

  def resolve_dep_sync_error(diff_data, key, id, values)
    values.each do |val|
      module_id = "#{id}_#{val[:id]}.txt"
      diff_data[key][OPERATION_RESOLVED_SYNC_ERROR][module_id] = val
    end
    diff_data
  end
end
