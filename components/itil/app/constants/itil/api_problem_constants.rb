# frozen_string_literal: true

module Itil::ApiProblemConstants
  PROBLEM_FILTER = %w( my_open unassigned closed change_requested deleted all known_error ).freeze
  PROBLEM_PLANNING_FIELDS = [problem_cause: {}, problem_impact: {}, problem_symptom: {}]
  PROBLEM_PLANNING_FIELDS_ARRAY = %W( problem_cause problem_impact problem_symptom )
  TICKET_ASSOCIATION_FIELDS = %w(ticket_id ticket_ids).freeze
  PROBLEM_PLANNING_DESCRIPTION = []
  PROBLEM_BUILD_OBJECT_EXCEPT = %w( description attachments agent_id assets custom_fields problem_cause problem_impact problem_symptom).freeze | TICKET_ASSOCIATION_FIELDS
  PROBLEM_ARRAY_FIELDS = %w( attachments ).freeze
  PROBLEM_FIELDS = %w( email requester_id group_id description agent_id custom_fields due_by department_id subject category sub_category item_category status priority impact known_error assets).freeze | PROBLEM_ARRAY_FIELDS | PROBLEM_PLANNING_FIELDS | TICKET_ASSOCIATION_FIELDS
  PROBLEM_FIELDS_FOR_ADMIN = %w(created_at updated_at).freeze
  PROBLEM_VALIDATABLE_DELEGATOR_ATTRIBUTES = %w( category email sub_category item_category group_id owner_id department_id priority impact subject requester_id status known_error due_by ).freeze
  SIDE_LOADING_PRIVATE_API = %w(requester problem_status agent department group)
  MOVE_WS_ACTIONS = %i(move_ws move_workspace)

  def problem_table_ui_columns
    @ember_problem_ui_columns ||= [
      {name: :display_id, key: :display_id, label: 'Problem ID', position: 1, selected: true, default: true, column: 'display_id', fixed: true, sideload: true},
      {name: :ticket_subject, key: :subject, label: 'Subject', position: 1, selected: true, default: true, column: 'ticket_subject', fixed: true},
      {name: :requester, key: 'requester.name', label: 'Requester', position: 2, selected: true, default: true, column: 'requester_id', association: :requester},
      {name: :status, key: :status_name, label:  'Status', position: 3, selected: true, default: true, column: 'status', association: :problem_status},
      {name: :priority, key: :priority_name, label: 'Priority', position: 4, selected: true, default: true, column: 'priority'},
      {name: :assigned_to, key: 'agent.name', label: 'Assigned To', position: 5, selected: true, default: true, column: 'owner_id', association: [:agent, :group]},
      {name: :department_name, key: 'department.name', label: 'Department', position: 6, selected: true, default: true, association: :department, join: 'itil_departments', column: 'itil_departments.name',
                              custom_label: 'problem_fields.fields.department_msp', custom_label_feature: :msp_plugin},
      {name: :created_at_date, key: :created_at, label: 'Created Date', position: 7, selected: false, default: true, column: 'created_at'},
      {name: :due_date, key: :due_by, label: 'Due by', position: 8, selected: false, default: true, column: 'due_by'},
      {name: :impact, key: :impact_name, label: 'Impact', position: 9, selected: false, default: true, column: 'impact'}
    ]
  end
  module_function :problem_table_ui_columns

  def workload_table_ui_columns
    @@ember_workload_table_ui_columns ||= [
      {name: :planned_start_date, key: :planned_start_date, label: 'Planned Start Date', selected: false, position: 10, column: 'planned_start_date', default: true},
      {name: :planned_end_date, key: :planned_end_date, label: 'Planned End Date', selected: false, position: 11, column: 'planned_end_date', default: true},
      {name: :planned_effort, key: :planned_effort, label: 'Planned Effort', selected: false, position: 12, column: 'planned_effort', default: true}
    ]
  end
  module_function :workload_table_ui_columns

  def category_fields
    @@ember_category_fields ||= [
      {name: :category, key: :category, label: 'Category', position: 10, selected: false, column: 'category', default: true},
      {name: :sub_category, key: :sub_category, label: 'Sub-Category', position: 11, selected: false, column: 'sub_category', default: true},
      {name: :item_category, key: :item_category, label: 'Item', position: 12, selected: false, column: 'item_category', default: true}
    ]
  end
  module_function :category_fields

  def default_selected_columns
    @@default_selected_columns ||= {
      display_id: 'display_id',
      ticket_subject: 'subject',
      requester: 'requester_id',
      status: 'status',
      priority: 'priority',
      assigned_to: 'owner_id',
      department_name: 'itil_departments.name'
    }
  end
  module_function :default_selected_columns

  def default_column_names
    @@default_column_names ||= {
      display_id: 'display_id',
      ticket_subject: 'subject',
      requester: 'requester_id',
      status: 'status',
      priority: 'priority',
      assigned_to: 'owner_id',
      department_name: 'itil_departments.name',
      created_at_date: 'created_at',
      due_date: 'due_by',
      impact: 'impact',
      category: 'category',
      sub_category: 'sub_category',
      item_category: 'item_category'
    }
  end
  module_function :default_column_names

  def workspace_table_ui_columns
    @@ember_workspace_table_ui_columns ||= [
      {name: :workspace, key: :workspace_id, label: 'Workspace', selected: false, position: 13, column: 'workspaces.name', default: true}
    ]
  end
  module_function :workspace_table_ui_columns
end
