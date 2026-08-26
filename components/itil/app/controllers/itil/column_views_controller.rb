# frozen_string_literal: true

class Itil::ColumnViewsController < PersonalisedColumnsViewsController
  include Itil::TableViewMethods

  private

  def module_constant
    Itil.const_get("#{cname.capitalize}Constants")
  end

  def default_table_ui_columns
    table_ui_column_constants
  end

  def sanitize_columns
    return false unless (params[:columns].keys - sideload_columns).size <= Itil::ApiItilConstants::ITIL_COLUMNS_LIMIT
    possible_columns = current_account.public_send("#{cname}_fields_from_cache").select { |x| !x.is_default_field? && !x.field_type.eql?('custom_paragraph') }.map(&:name)
    possible_columns.concat(current_account.public_send("#{cname}_nested_fields").pluck(:name))
    possible_columns.concat(non_custom_fields)
    possible_columns.uniq!
    return params_hash(params)[:columns].all? { |column_name, _v| possible_columns.include?(column_name) }
  end

  # adding check for columns that are mandatory on column customiser UI
  def mandatory_columns_present?
    params[:columns].present? && params[:columns].key?('ticket_subject') && params[:columns].key?('display_id')
  end

  def non_custom_fields
    return non_custom_columns.keys.map(&:to_s) unless ember_view?
    columns = "Itil::Api#{cname.capitalize}Constants".constantize.default_column_names.keys.map(&:to_s)
    columns |= %w(planned_start_date planned_end_date planned_effort) if Account.current.workload_management_enabled?
    columns |= %w(workspace) if Workspace.multi_workspace_mode?
    columns
  end

  def category_fields
    ember_view? ? "Itil::Api#{cname.capitalize}Constants".constantize.category_fields : super
  end

  def feature_name
    :itil_modules
  end

  def render_fields
    render_view(PersonalisedColumnsViewBlueprint, @header_fields, 200, view: blueprint_view, root: :headers)
  end

  def blueprint_view
    :table_ui_headers
  end
end
