# frozen_string_literal: true
class Problem::PersonalisedColumnsViewsController < Itil::ColumnViewsController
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
    format_fields default_table_ui_columns
  end

  def default_table_ui_columns
    columns = ember_view? ? Itil::ApiProblemConstants.problem_table_ui_columns : Itil::ApiItilConstants::PROBLEM_TABLE_UI_COLUMNS
    if Account.current.workload_management_enabled?
      columns |= ember_view? ? Itil::ApiProblemConstants.workload_table_ui_columns : Itil::ApiItilConstants::PROBLEM_WORKLOAD_TABLE_UI_COLUMNS
    end
    return columns unless Workspace.multi_workspace_mode?
    columns | (ember_view? ? Itil::ApiProblemConstants.workspace_table_ui_columns : Itil::ApiItilConstants::PROBLEM_WORKSPACE_TABLE_UI_COLUMNS)
  end

  def blueprint_view
    :problem_table_headers
  end

  def ember_view?
    return @ember_enabled if defined?(@ember_enabled)
    @ember_enabled = ember_source? && !request.path.include?('api/_/problem_personalised_columns_views') # Legacy endpoint check
  end
end
