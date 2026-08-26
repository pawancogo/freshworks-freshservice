module Ticket::TableViewMethods

  def archived_view?
    false # can be overridden if needed
  end

  def customized_columns
    ::Ticket::ApiTicketConstants.default_column_names
  end

  def default_columns
    ::Ticket::ApiTicketConstants.default_selected_columns
  end

  def table_name
    archived_view? ? "archived_tickets" : controller_name
  end

  def filter_name
    "all_#{controller_name}".freeze
  end

  def filter_type
    type = archived_view? ? 'ArchivedTicket' : controller_name.singularize.titleize
    "Helpdesk::Filters::Custom#{type}Filter"
  end

  def fetch_table_default_fields
    columns = load_constant::TABLE_UI_COLUMNS
    columns |= load_constant::WORKLOAD_TABLE_UI_COLUMNS if Account.current.workload_management_enabled?
    columns |= load_constant::CREATED_BY_UI_COLUMN if Account.current.created_by_field?
    (format_fields columns).each { |field| field[:label] = fetch_field_label(field) }
  end

  def table_custom_fields
    field_types = ember_view? ? ['custom_paragraph'] : %w(custom_paragraph custom_lookup custom_multi_lookup)
                  current_context.all_ticket_custom_fields(exclude_archived: true).select { |field| field.is_a?(Helpdesk::TicketField) && !field_types.include?(field.field_type) }
  end

  def fetch_ticket_fields
    # res  = format_fields load_constant::MODULE_SPECIFIC_FIELDS
    return (format_fields load_constant::PRIORITY_MATRIX_FIELDS).each { |field| field[:label] = fetch_field_label(field) } if current_account.urgency_impact_present?
  end

  def load_association
    [:group]
  end

  def cust_nested_fields
    'nested_ticket_fields'
  end

  def custom_ticket_field_association(field_name = nil)
    return [] unless field_name.present?
    field_name = field_name.to_sym
    # ff_columns will be used to store the Flexifield column names which are selected in Table view.
    Current.ff_columns ||= []
    if Account.current.flexifields_names_from_cache.key?(field_name) || Account.current.memoized_non_filterable_ticket_fields_by_name.key?(field_name.to_s)
      Current.ff_columns << Account.current.flexifields_names_from_cache[field_name] if Account.current.flexifields_names_from_cache.key?(field_name)
      [:flexifield_data, :non_filterable_data, :ticket_additional_data]
    else
      :multi_select_values
    end
  end

  def failed_ids
    JSON.parse(params[:failed_ids])
  end

  def fetch_priority_values
    TicketConstants.ticket_customizable_choices('agent_choices', 'priority').collect { |priority| {id: priority.last, name: priority.first, key: TicketConstants::PRIORITY_NAMES_BY_KEY[priority.last] } }
  end

  def fetch_status_values
    Helpdesk::TicketStatus.status_names_from_cache(current_account).collect{|status| {id: status[0], name: status[1]}}
  end

  def allowed_fields
    ::Ticket::ApiTicketConstants::ALLOWED_QUICK_ASSIGN_FIELDS
  end

  def fetch_field_label(field)
    field_name_to_label = Helpdesk::TicketField.customised_labels_for_default_fields
    field_name_to_label[field[:name]] || field[:label]
   end

  def tickets_column_list
    ticket_columns = (@selected_columns.map { |col, _index| ::Ticket::ApiTicketConstants::NON_CUSTOM_COLUMN_NAMES[col] && ::Ticket::ApiTicketConstants::NON_CUSTOM_COLUMN_NAMES[col][:column] } & Helpdesk::Ticket.column_names)
      .push('id', 'account_id', 'display_id', 'status', 'frDueBy', 'due_by', 'group_id', 'requester_id', 'responder_id', 'ticket_type', 'department_id_value').to_set
    ticket_columns.add('workspace_id')
    ticket_columns.map { |col, _index| "helpdesk_tickets.#{col}" }.join(',')
  end
end
