# frozen_string_literal: true

module Export::CustomReports::Constants::Ticket
  RESOURCE = 'helpdesk_ticket'

  RESOURCE_MAPPING = {
    department_id: { label: 'Name', resource: 'helpdesk_department', association_label: 'Department' },
    agent_id: { label: 'Name', resource: 'helpdesk_user', association_label: 'Agent' },
    responder_id: { label: 'Name', resource: 'helpdesk_user', association_label: 'Agent' },
    associated_problem: { label: 'ID', resource: 'itil_problem', association_label: 'Associated Problems' },
    req_email: { label: 'Emails', resource: 'helpdesk_user', association_label: 'Requester' },
    survey_result: { label: 'Sentiment', resource: 'latest_ticket_survey_result', association_label: 'Associated Survey' },
    survey_name: { label: 'Survey Name', resource: 'latest_ticket_survey_result', association_label: 'Associated Survey' },
    rating: { label: 'Rating', resource: 'latest_ticket_survey_result', association_label: 'Associated Survey' },
    short_text_response: { label: 'Short Text Response', resource: 'latest_ticket_survey_result', association_label: 'Associated Survey' },
    group_id: { label: 'Name', resource: 'helpdesk_group', association_label: 'Agent Group' },
    requested_for: { label: 'Name', resource: 'helpdesk_user', association_label: 'Requested For' },
    requester_id: { label: 'Name', resource: 'helpdesk_user', association_label: 'Requester' },
    req_location_id: { label: 'Location', resource: 'helpdesk_user', association_label: 'Requester' },
    associated_change: { label: 'ID', resource: 'itil_change', association_label: 'Changes Initiating' },
    change_cause: { label: 'ID', resource: 'itil_change', association_label: 'Changes Caused' },
    status: { label: 'Status', resource: RESOURCE },
    parent_ticket_id: { label: 'ID', resource: 'helpdesk_ticket', association_label: 'Parent Ticket' },
    created_at_date: { label: 'created_at', resource: RESOURCE },
    assigned_at_date: { label: 'assigned_at', resource: RESOURCE },
    resolved_at_date: { label: 'resolved_at', resource: RESOURCE },
    closed_at_date: { label: 'closed_at', resource: RESOURCE },
    due_by_time: { label: 'due_by', resource: RESOURCE },
    avg_response_time: { label: 'avg_response_time_bhrs', resource: RESOURCE },
    ticket_age: { label: 'Elapsed Time in Calendar Hours', resource: RESOURCE },
    last_updated_time: { label: 'updated_at', resource: RESOURCE },
    category: { label: 'Category', resource: RESOURCE },
    sub_category: { label: 'Sub-Category', resource: RESOURCE },
    item_category: { label: 'Item Category', resource: RESOURCE },
    service_item: { label: 'Service Item', resource: RESOURCE },
    service_category: { label: 'Service Category', resource: RESOURCE },
    elapsed_time: { label: 'Elapsed Time Since SLA Breach in Calendar Hours', resource: RESOURCE },
    item_stage:{ label: 'stage', resource: RESOURCE },
    estimated_delivery: { label: 'delivery_time', resource: RESOURCE },
    item_quantity: { label: 'requested_item_quantity', resource: RESOURCE },
    cost: { label: 'item_unit_cost', resource: RESOURCE },
    cost_per_request: { label: 'total_cost', resource: RESOURCE }
  }

  SAME_RESOURCE_ASSOCIATION_ATTRIBUTE = [
    'Parent Ticket'
  ]
end
