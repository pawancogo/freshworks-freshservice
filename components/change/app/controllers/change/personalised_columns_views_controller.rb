# frozen_string_literal: true
class Change::PersonalisedColumnsViewsController < Itil::ColumnViewsController
  before_action :api_set_locale

  #added a dummy controller for privilege
  def cname
    params[:type].downcase
  end

  def sanitize_columns
    return false unless mandatory_columns_present?
    super
  end

  def fetch_table_default_fields
    (format_fields default_table_ui_columns).each { |c| c[:label] = fetch_field_label(c) }
  end

  def default_table_ui_columns
    columns = ember_view? ? Itil::ApiChangeConstants.change_table_ui_columns : Itil::ApiItilConstants::CHANGE_TABLE_UI_COLUMNS
    if Account.current.workload_management_enabled?
      columns |= ember_view? ? Itil::ApiChangeConstants.workload_table_ui_columns : Itil::ApiItilConstants::CHANGE_WORKLOAD_TABLE_UI_COLUMNS
    end
    if ember_view?
      columns |= Itil::ApiChangeConstants.change_filters_v2_columns
      columns |= Itil::ApiChangeConstants.due_by_table_ui_columns if Account.current.change_sla_policy_enabled?
    end
    return columns unless Workspace.multi_workspace_mode?
    columns | (ember_view? ? Itil::ApiChangeConstants.workspace_table_ui_columns : Itil::ApiItilConstants::CHANGE_WORKSPACE_TABLE_UI_COLUMNS)
  end

  def blueprint_view
    :change_table_headers
  end

  def ember_view?
    return @ember_enabled if defined?(@ember_enabled)
    @ember_enabled = ember_source? && !request.path.include?('api/_/change_personalised_columns_views') # Legacy endpoint check
  end

  def sortable_custom_field_type?(field)
    ::Itil::ApiChangeConstants::SORTABLE_CUSTOM_FIELDS_TYPES.include?(field.field_type.to_sym)
  end

  def add_category_sort_attributes(hsh, field)
    hsh[:is_sortable], hsh[:sort_key] = true, field[:name]
  end
end
