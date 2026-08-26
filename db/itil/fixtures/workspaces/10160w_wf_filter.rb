# frozen_string_literal: false
# TODO: To move this fixture inside fixture handler after fixture handler facilitates params accepted from request.

def self.workspace_id
  Current.workspace_creation_seeding[:workspace_id]
end

@template_type = Current.workspace_creation_seeding[:template_type].to_sym
account = Account.current
def self.selected_request_type
  Current.workspace_creation_seeding[:selected_request_type]
end

def self.workspace
  Workspace.current
end
user = User.current

def self.deleted_condition(input)
  { 'condition' => 'deleted', 'operator' => 'is', 'value' => input}
end

def self.spam_condition(input)
  { 'condition' => 'spam', 'operator' => 'is', 'value' => input}
end

def self.it_custom_filters_wf
  {
    "#{workspace.name} Incidents" => [{ 'condition' => 'ticket_type', 'operator' => 'is', 'value' => 'Incident'}, { 'condition' => 'workspace_id', 'operator' => 'is', 'value' => workspace_id }, spam_condition(false), deleted_condition(false)],
    "#{workspace.name} Service Requests" => [{ 'condition' => 'ticket_type', 'operator' => 'is', 'value' => 'Service Request'}, { 'condition' => 'workspace_id', 'operator' => 'is', 'value' => workspace_id }, spam_condition(false), deleted_condition(false)]
  }.tap do |it_filters|
    it_filters["#{workspace.name} Major Incidents"] = [{ 'condition' => 'ticket_type', 'operator' => 'is', 'value' => 'Major Incident'}, { 'condition' => 'workspace_id', 'operator' => 'is', 'value' => workspace_id }, spam_condition(false), deleted_condition(false)] if account.features_included?(:major_incident)
    it_filters["#{workspace.name} Status Page Incidents"] = [{ 'condition' => "helpdesk_schema_less_tickets.#{Helpdesk::SchemaLessTicket.status_page_ref_id}", 'operator' => 'is_provided', 'value' => 'is_provided' }, { 'condition' => 'workspace_id', 'operator' => 'is', 'value' => workspace_id }, spam_condition(false), deleted_condition(false)] if account.features_included?(:status_page)
  end
end

def self.hr_custom_filters_wf
  request_type = selected_request_type || Workspace::TEMPLATE_DEFAULT_REQUEST_TYPES[@template_type]
  {
    "#{workspace.name} #{request_type.pluralize}" => [{ 'condition' => 'ticket_type', 'operator' => 'is', 'value' => request_type}, { 'condition' => 'workspace_id', 'operator' => 'is', 'value' => workspace_id }, spam_condition(false), deleted_condition(false)],
  }
end

def self.facilities_custom_filters_wf
  hr_custom_filters_wf
end

def self.finance_custom_filters_wf
  request_type = selected_request_type || Workspace::TEMPLATE_DEFAULT_REQUEST_TYPES[@template_type]
  {
    "#{workspace.name} #{request_type.pluralize}" => [{ 'condition' => 'ticket_type', 'operator' => 'is', 'value' => request_type}, { 'condition' => 'workspace_id', 'operator' => 'is', 'value' => workspace_id }, spam_condition(false), deleted_condition(false)],
  }
end

def self.all_purpose_custom_filters_wf
  workspace.it_like_template? ? it_custom_filters_wf : finance_custom_filters_wf
end

def self.legal_custom_filters_wf
  finance_custom_filters_wf
end

def self.blank_template_custom_filters_wf
  workspace.it_like_template? ? it_custom_filters_wf : finance_custom_filters_wf
end

filter_array = []
safe_send("#{@template_type}_custom_filters_wf").each do |name, filter_data|
  filter_array.push({account_id: account.id, name: "#{name}", match: :and, model_class_name: 'Helpdesk::Ticket', query_hash: filter_data,
                     visibility: {visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:workspace_agents], user_id: user.try(:id)}, workspace_id: workspace_id})
end

Helpdesk::Filters::CustomTicketFilter.seed_many(:account_id, :workspace_id, :name, filter_array)
