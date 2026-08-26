module Itil::TableViewMethods
  def fetch_table_default_fields
    table_ui_columns = table_ui_column_constants
    if params[:type].eql?('CHANGE')
      (format_fields table_ui_columns).each { |c| c[:label] = fetch_field_label(c) }
    else
      format_fields table_ui_columns
    end
  end

  def table_ui_column_constants
    table_ui_columns = Itil::ApiItilConstants.const_get("#{params[:type]}_TABLE_UI_COLUMNS")
    table_ui_columns = table_ui_columns | Itil::ApiItilConstants.const_get("#{params[:type]}_WORKLOAD_TABLE_UI_COLUMNS") if Account.current.workload_management_enabled?
    table_ui_columns = table_ui_columns | Itil::ApiItilConstants.const_get("#{params[:type]}_WORKSPACE_TABLE_UI_COLUMNS") if Workspace.multi_workspace_mode?
    table_ui_columns
  end

  def non_custom_columns
    non_cust_columns = Itil::ApiItilConstants.const_get("#{cname.upcase}_NON_CUSTOM_COLUMN_NAMES")
    non_cust_columns = non_cust_columns.dup.merge!({planned_start_date: {column: "planned_start_date"}, planned_end_date: {column: "planned_end_date"}, planned_effort: {column: "planned_effort"}}) if Account.current.workload_management_enabled?
    non_cust_columns = non_cust_columns.dup.merge!({workspace: { column: 'workspace.name', association: 'workspace' }}) if Workspace.multi_workspace_mode?
    non_cust_columns
  end

  def fetch_field_label(field)
    field_name_to_label = Itil::ChangeField.change_fields_custom_labels
    field_name_to_label[field[:name]] || field[:label]
  end

  def table_custom_fields
    if Workspace.multi_workspace_mode?
      workspace = Account.current.workspaces_from_cache_by_display_ids.fetch(params[:workspace_id].to_i, Account.current.workspaces_from_cache_by_display_ids[Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
    elsif Workspace.single_workspace_mode
      workspace = Account.current.workspaces_from_cache_by_display_ids.fetch(params[:workspace_id].to_i, Account.current.workspaces_from_cache_by_display_ids[Workspace.primary_workspace_display_id])
    else
      workspace = Account.current
    end
    workspace.safe_send("#{cname}_fields_from_cache").select { |field| !field.is_default_field? && field.field_type != 'custom_paragraph' }
  end

  def filter_name
    "all".freeze
  end

  def load_association
    ember_view? ? [] : [:group, :department]
  end

  def cust_nested_fields
    'nested_fields'
  end

  def fetch_priority_values
    if cname.eql?('change')
      Itil::ChangeConstants.priority_list_for_admin.collect { |value| {id: value[:option_id], name: value[:value], key: Itil::ChangeConstants::PRIORITY_NAMES_BY_KEY[value[:option_id]]} }
    else
      Itil.const_get("#{cname.capitalize}Constants::PRIORITY_KEYS_BY_TOKEN").collect { |key, value| {id: value, name: I18n.t(key), key: key.to_s} }
    end
  end

  def fetch_status_values
    Itil::Status.status_id_by_key(current_account, cname).collect{|status| {id: status[0], name: status[1]}}
  end

  def allowed_fields
    Itil::ApiItilConstants::ITIL_ALLOWED_QUICK_ASSIGN_FIELDS
  end
end
