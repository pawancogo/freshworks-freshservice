# frozen_string_literal: true

module Export::CustomReports::Constants::Change
  RESOURCE = 'itil_change'

  RESOURCE_MAPPING = {
    created_at: { label: 'Created Date', resource: RESOURCE },
    planned_start_date: { label: 'Planned start date', resource: RESOURCE },
    planned_end_date: { label: 'Planned End Date', resource: RESOURCE },
    assigned_at: { label: 'Assigned Date', resource: RESOURCE },
    closed_at: { label: 'Closed Date', resource: RESOURCE },
    status: { label: 'Status', resource: RESOURCE },
    priority: { label: 'Priority', resource: RESOURCE },
    impact: { label: 'Impact', resource: RESOURCE },
    risk: { label: 'Risk', resource: RESOURCE },
    change_type: { label: 'Change Type', resource: RESOURCE },
    approval_status: { label: 'Approval Status', resource: RESOURCE },
    owner_id: { label: 'Name', resource: 'helpdesk_user', association_label: 'Agent'},
    requester: { label: 'Name', resource: 'helpdesk_user', association_label: 'Requester'},
    agent: { label: 'Name', resource: 'helpdesk_user', association_label: 'Agent'},
    group_id: { label: 'Name', resource: 'helpdesk_group', association_label: 'Agent Group'},
    group: { label: 'Name', resource: 'helpdesk_group', association_label: 'Agent Group'},
    category: { label: 'Category', resource: RESOURCE},
    associated_problems_count: { label: 'associated_problem_count', resource: RESOURCE},
    time_to_close_in_chrs: {  label: 'time_to_close', resource: RESOURCE},
    subject: { label: 'subject', resource: RESOURCE },
    description: { label: 'description', resource: RESOURCE },
    department: { label: 'Name', resource: 'helpdesk_group', association_label: 'Department'},
    requester_id: {label: 'Name', resource: 'helpdesk_user', association_label: 'Requester'}
  }
end
