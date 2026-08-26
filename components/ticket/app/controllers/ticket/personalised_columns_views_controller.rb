# frozen_string_literal: true
class Ticket::PersonalisedColumnsViewsController < PersonalisedColumnsViewsController
  include Ticket::TableViewMethods

  before_action :api_set_locale

  private

  def cname
    'ticket'
  end

  def sanitize_columns
    return false if !(params[:columns].present? && mandatory_columns_present?)
    # when we created a personalised columns view with 20 columns without requester field via legacy and switching to ember table & trying to
    # save the same view it's throwing the error as the requester field is mandatory in the ember and getting the 21 columns in the backend
    return false unless (params[:columns].keys - sideload_columns).size <= ::Ticket::ApiTicketConstants::TICKET_COLUMNS_LIMIT + 1
    possible_ticket_columns = current_account.active_ticket_fields.all_custom_fields.where.not(field_type: 'custom_paragraph').map(&:name)
    possible_ticket_columns.concat(current_account.active_nested_ticket_fields.pluck(:name))
    possible_ticket_columns.concat(non_custom_fields)
    possible_ticket_columns.uniq!
    return params_hash(params)[:columns].all? { |column_name, _v| possible_ticket_columns.include?(column_name) }
  end

  # adding check for columns that are mandatory on column customiser UI
  def mandatory_columns_present?
    # In legacy only subject and display_id are mandatory
    valid = params[:columns].key?('ticket_subject') && params[:columns].key?('display_id')
    # In ember requester field is also mandatory
    return valid unless ember_view?
    valid && params[:columns].key?('requester')
  end

  # Temporarily overriding these methods for ember UI. We need to check and revert once old UI is deprecated.
  def fetch_table_default_fields
    (format_fields default_table_ui_columns).each { |field| field[:label] = fetch_field_label(field) }
  end

  def module_constant
    TicketConstants
  end

  def default_table_ui_columns
    columns = ember_view? ? ::Ticket::ApiTicketConstants.table_ui_columns : ::Ticket::ApiTicketConstants::TABLE_UI_COLUMNS
    columns |= ::Ticket::ApiTicketConstants.workspace_table_ui_columns if Workspace.multi_workspace_mode? && ember_view?
    columns |= ember_view? ? ::Ticket::ApiTicketConstants.workload_table_ui_columns : ::Ticket::ApiTicketConstants::WORKLOAD_TABLE_UI_COLUMNS if Account.current.workload_management_enabled?
    columns |= ::Ticket::ApiTicketConstants.created_by_ui_column if Account.current.created_by_field?
    columns |= ::Ticket::ApiTicketConstants.ticket_filters_v2_columns
    columns |= ::Ticket::ApiTicketConstants.skill_ui_column if ::Account.current.agent_skills_configured?
    columns |= ::Ticket::ApiTicketConstants.xla_ui_column if Account.current.itsm_ticket_xla_policy?
    columns
  end

  def category_fields
    ember_view? ? ::Ticket::ApiTicketConstants.category_fields : ::Ticket::ApiTicketConstants::CATEGORY_FIELDS
  end

  def non_custom_fields
    columns = ember_view? ? ::Ticket::ApiTicketConstants.default_column_names.keys.map(&:to_s) : ::Ticket::ApiTicketConstants::NON_CUSTOM_COLUMN_NAMES.keys.map(&:to_s)
    columns |= %w( planned_start_date planned_end_date planned_effort ) if Account.current.workload_management_enabled?
    columns |= %w( skill_name ) if ::Account.current.agent_skills_configured?
    columns |= %w( xla_score ) if Account.current.itsm_ticket_xla_policy?
    columns
  end

  def fetch_ticket_fields
    fields = ember_view? ? ::Ticket::ApiTicketConstants.priority_matrix_fields : ::Ticket::ApiTicketConstants::PRIORITY_MATRIX_FIELDS
    return format_fields(fields).each { |field| field[:label] = fetch_field_label(field) } if current_account.urgency_impact_present?
  end

  def render_fields
    render_view(PersonalisedColumnsViewBlueprint, @header_fields, 200, view: :ticket_table_headers, root: :headers)
  end

  def ember_view?
    return true
  end

  def sortable_custom_field_type?(field)
    ::Ticket::ApiTicketConstants::SORTABLE_CUSTOM_FIELDS_TYPES.include?(field.field_type.to_sym)
  end

  def add_sort_attributes(hsh, field)
    super
    return unless %w(custom_number custom_decimal).include?(field.field_type) && hsh[:sort_key].starts_with?('gf_')
    hsh[:sort_key] = hsh[:sort_key].sub('gf_int_', 'gf_int').sub('gf_decimal_', 'gf_decimal')
  end

  def add_category_sort_attributes(hsh, field)
    hsh[:is_sortable], hsh[:sort_key] = true, field[:name]
  end
end
