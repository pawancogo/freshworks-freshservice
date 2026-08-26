# frozen_string_literal: true

module Sandbox::Helper::ConflictUtil
  include Sandbox::Constants
  include Sandbox::HelperMethods
  include Sandbox::Handler::DiffDecorator
  include Sandbox::ConflictConstants

  def handle_sandbox_source(diff_conflict, id, column_name, during_test_sync = false)
    return diff_conflict unless diff_conflict.key?(:conflict)
    conflict_key = (during_test_sync ? "#{id}.txt".to_sym : "#{id}.txt")
    diff_conflict[:modified] = {} unless diff_conflict[:modified].present?
    diff_conflict[:modified][conflict_key] = {} if diff_conflict[:modified][conflict_key].blank?
    diff_conflict[:modified][conflict_key][column_name] = diff_conflict[:conflict][conflict_key].delete(column_name) if diff_conflict.dig(:conflict, conflict_key).present? && diff_conflict[:conflict][conflict_key].key?(column_name)
    diff_conflict[:conflict].delete(conflict_key) if diff_conflict[:conflict][conflict_key].blank?
    diff_conflict.delete(:conflict) if diff_conflict[:conflict].blank?
    diff_conflict
  end

  def handle_prod_source(diff_conflict, id, column_name)
    return diff_conflict unless diff_conflict.key?(:conflict)
    if diff_conflict[:conflict]["#{id}.txt"].key?(column_name)
      diff_conflict[:conflict]["#{id}.txt"].delete(column_name)
      diff_conflict[:conflict].delete("#{id}.txt") if diff_conflict[:conflict]["#{id}.txt"].blank?
    end
    diff_conflict[:conflict].delete("#{id}.txt") if diff_conflict[:conflict]["#{id}.txt"].blank?
    diff_conflict.delete(:conflict) if diff_conflict[:conflict].blank?
    diff_conflict
  end

  # rubocop:disable Security/YAMLLoad
  def get_system_diff(prod_account_id, sandbox_account_id, workspace_display_id = nil)
    diff_path = diff_content_path(prod_account_id, sandbox_account_id, nil, workspace_display_id)
    diff_data = CloudAdapter::Storage.read(diff_path, S3_CONFIG[:bucket])
    YAML.load(diff_data)
  end

  def ui_diff(prod_account_id, sandbox_account_id, workspace_display_id = nil)
    ui_diff_path = diff_content_path(prod_account_id, sandbox_account_id, Sandbox::Constants::UI_DIFF, workspace_display_id)
    ui_diff = CloudAdapter::Storage.read(ui_diff_path, S3_CONFIG[:bucket])
    YAML.load(ui_diff)
  end
  # rubocop:enable Security/YAMLLoad

  def update_diff_to_s3(prod_account_id, sandbox_account_id, diff_data, ui_diff_data, workspace_display_id = nil)
    content_path = diff_content_path(prod_account_id, sandbox_account_id, nil, workspace_display_id)
    CloudAdapter::Storage.store(content_path, diff_data.to_yaml, S3_CONFIG[:bucket])
    ui_diff_path = diff_content_path(prod_account_id, sandbox_account_id, Sandbox::Constants::UI_DIFF, workspace_display_id)
    CloudAdapter::Storage.store(ui_diff_path, ui_diff_data.deep_symbolize_keys.to_yaml, S3_CONFIG[:bucket])
  end

  def handle_model_name(mod_name)
    if mod_name == 'itil/cab'
      mod_name = 'group'
    elsif mod_name == 'agent' || mod_name == 'requester'
      mod_name = 'user'
    elsif  mod_name == 'service_catalog'
      mod_name = 'catalog/item'
    elsif ITIL_CUSTOM_FIELDS.include?(mod_name)
      mod_name = 'itil/custom_form_field'
    elsif %w(ticket_task_form problem_task_form change_task_form release_task_form).include?(mod_name)
      mod_name = 'service_form'
    end
    mod_name
  end

  def child_mod_name(mod_name)
    if mod_name == 'itil/business_object'
      mod_name = 'lego/lego_record'
    end
    mod_name
  end

  def delete_empty_key(parsed_data)
    parsed_data.delete(:dependent) unless parsed_data[:dependent].present?
    parsed_data.delete(:parent) unless parsed_data[:parent].present?
    parsed_data
  end

  def get_conflict_handler_class(mod)
    return 'Workflow' if mod == 'workflow/wf_base'
    return 'StateFlow' if mod == 'state_machine/state_flow'
  end

  def fetch_column_name(mod_name, col_name, id, conflict_mapper)
    (col_name == :sla_targets && CONFLICT_MAPPER_CHILD_MODULES.include?(mod_name.to_s)) ? conflict_mapper[:"#{id}.txt"].keys : Array(col_name)
  end

  def fetch_child_system_diff_ids(diff_conflict, system_diff_id)
    return [] if diff_conflict.blank? || diff_conflict[:conflict].blank?
    files = diff_conflict[:conflict].keys
    ids = files.map { |file| file.split(".txt")[0] }
    ids.select { |k| k.starts_with?(system_diff_id) }
  end
end
