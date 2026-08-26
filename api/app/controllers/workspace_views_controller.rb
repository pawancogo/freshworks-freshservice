# frozen_string_literal: true

class WorkspaceViewsController < PersonalisedColumnsViewsController
  before_action :api_set_locale
  before_action :sanitize_view_pref_params, only: [:set_view_preference]
  def save
    ensure_workspace_id
    super
  end

  def show
    ensure_workspace_id
    super
  end

  def set_view_preference
    current_user.update_columns(text_uc01: current_user.text_uc01.deep_merge(agent_preferences: { client_ui_preference: @view_preference }))
    head :no_content
  end

  private

  def fetch_table_default_fields
    default_table_ui_columns
  end

  def fetch_cust_fields
    table_custom_fields.each_with_object([]) do |field, res|
      position = @selected_columns[field.name.to_sym]
      h = {
        name: field.name,
        label: field.label,
        selected: !!position,
        position: position,
        field_type: field.field_type,
        custom: true,
        frozen: frozen_field?(field.name),
        key: "custom_fields.#{field.field_display_name}"
      }
      add_sort_attributes(h, field) if sortable_custom_field_type?(field)
      h[:date_only] = true if field.field_type.to_sym == :custom_date && field.date_only?
      res << h
    end
  end

  def fetch_all_fields
    @header_fields = []
    @selected_columns = @personalised_columns_view.present? ? @personalised_columns_view.data_set['columns'].symbolize_keys! : {}
    @frozen_columns = @personalised_columns_view.present? ? @personalised_columns_view.data_set['frozen_columns'] : nil
    @header_fields.concat(fetch_table_default_fields)
    fetch_position_and_selected if @personalised_columns_view
    @header_fields += fetch_cust_fields
  end

  def cname
    'workspace'
  end

  def sanitize_columns
    return false unless columns_present_and_valid?
    return false unless within_column_limit?
    params_hash(params)[:columns].all? do |column_name, _|
      allowed_columns.include?(column_name)
    end
  end

  def mandatory_columns_present?
    valid = params[:columns].key?('name') && params[:columns].key?('id')
    return valid
  end

  def default_table_ui_columns
    columns = ApiWorkspaceConstants::table_ui_columns
    columns
  end

  def table_custom_fields
    Account.current.workspace_form_from_cache.active_custom_fields.reject { |field| field.field_type == 'custom_paragraph' }
  end

  def frozen_field?(column)
    @frozen_columns.nil? ? false : @frozen_columns.include?(column.to_s)
  end

  def ensure_workspace_id
    params[:workspace_id] ||= Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
  end

  def render_fields
    render_view(PersonalisedColumnsViewBlueprint, @header_fields, 200, view: :workspace_table_headers, root: :headers)
  end

  def ember_view?
    true
  end

  def sortable_custom_field_type?(field)
    ApiWorkspaceConstants::SORTABLE_CUSTOM_FIELDS_TYPES.include?(field.field_type.to_sym)
  end

  def columns_present_and_valid?
    params[:columns].present? && mandatory_columns_present?
  end

  def within_column_limit?
    (params[:columns].keys - sideload_columns).size <= ApiWorkspaceConstants::WORKSPACE_COLUMNS_LIMIT + 1
  end

  def allowed_columns
    @allowed_columns ||= begin
                           columns = ApiWorkspaceConstants.default_column_names.keys.map(&:to_s)
                           columns.concat(table_custom_fields.map(&:name)) if table_custom_fields.present?
                           columns.uniq
                         end
  end

  def sanitize_view_pref_params
    @view_preference = params.delete(:view_preference)&.to_sym
    render_request_error(:bad_request, 400) unless ApiWorkspaceConstants::VIEW_PREFERENCES.include? @view_preference
  end
end
