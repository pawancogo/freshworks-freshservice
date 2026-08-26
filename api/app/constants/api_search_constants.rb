module ApiSearchConstants
  FIELDS = %w(query include search_term).freeze
  DEFAULT_INDEX_FIELDS = ApiConstants::DEFAULT_INDEX_FIELDS
  DEFAULT_PAGE = 1
  MAX_PAGE = 10
  MAX_ITEMS_PER_PAGE = 30
  TICKET_ASSOCIATIONS = { 'ticket' => { model: 'Helpdesk::Ticket', associations: [{ flexifield: :flexifield_def }, :schema_less_ticket, :flexifield] } }.freeze
  TICKET_FILTER_ASSOCIATIONS_WITH_NON_FILTERABLE_DATA = { 'ticket' => { model: 'Helpdesk::Ticket', associations: [:flexifield_data, :schema_less_ticket, :flexifield, :ticket_body, :multi_select_values, :itil_ticket, :department, :ticket_additional_data, :non_filterable_data] } }.freeze
  CONTACT_ASSOCIATIONS = { 'user' => { model: 'User', associations: [:flexifield, :user_emails, :department_users] } }.freeze
  AGENT_ASSOCIATIONS = { 'user' => { model: 'Agent', find_by: 'user_id', associations: [{user: :flexifield}, :level] } }.freeze
  FQ_FALLBACK_SCHEMA = 'user_fallback_db'.freeze
  SORT_BY = 'created_at'.freeze
  SORT_DIRECTION = 'desc'.freeze
  EXPORT_SORT_BY = 'display_id'.freeze
  EXPORT_SORT_DIRECTION = 'asc'.freeze
  NAME_COLUMN = 'name'.freeze
end.freeze
