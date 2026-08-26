# frozen_string_literal: true
class Workflow::Scheduled::TicketQueryBuilder < Workflow::Scheduled::BaseQueryBuilder
  include Workflow::Scheduled::QueryBuilderHelperMethods

  def initialize(column_name)
    super(column_name)
  end

  def class_name
    Helpdesk::Ticket
  end

  def state_class_name
    Helpdesk::TicketState
  end

  def custom_field_class
    Flexifield
  end

  def module_type
    'ticket'
  end

  QUERY_COLUMNS = {
    'from_email' => 'users.email',
    'contact_name' => 'users.name',
    'department_name' => 'itil_departments.name',
    'st_survey_rating' => 'helpdesk_schema_less_tickets.int_tc01',
    'to_emails' => 'helpdesk_schema_less_tickets.to_emails'
  }

  def obtain_db_column
    super
    return direct_column(key) if direct_column?(key)
    return subject_or_description_column if subject_or_description_column?(key)
    return item_id_column if requested_item?(key) # For Requested Items.
    return department_column if department_id?(key)
    return department_name_column if department_name?(key)
    return state_column(key) if state_column?(key)
    return description_column if description_column?(key)
    return QUERY_COLUMNS[key] if ticket_query_column?(key)
    return custom_field_column_name(key)
  end

  private

  def requested_item?(attr)
    'requested_catalog_items'.eql?(attr)
  end

  def item_id_column
    'catalog_requested_items.item_id'
  end

  # For tickets alone we are using department_name, for itil modules it will be department_id, hence we are not handling this dynamically.
  def department_name_column
    'itil_departments.name'
  end

  def department_name?(attr)
    'department_name'.eql?(attr)
  end

  # overridden method for ticket's special value
  def department_column
    return "#{class_name.table_name}.department_id_value"
  end

  def ticket_query_column?(attr)
    QUERY_COLUMNS.key?(attr)
  end
end
