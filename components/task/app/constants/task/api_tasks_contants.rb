# frozen_string_literal: true
module Task
  module ApiTasksContants
    FILTER_TYPE = { default_task_filter: 10}

    TABLE_VIEW_PREFERENCES = [:table, :compact]

    DUE_BY_TYPES = [
      [ :all_due,         'all_due',               1 ],
      [ :due_today,       'due_today',             2 ],
      [ :due_tomo,        'due_tomo',              3 ],
      [ :due_next_eight,  'due_next_eight',        4 ],
      [ :upcoming,        'upcoming',              5 ]
    ]

    DUE_BY_TYPES_KEYS_BY_TOKEN = Hash[DUE_BY_TYPES.map { |i| [i[0], i[2]] }]

    ORDER_TYPE = %w(asc desc)

    SUPPORTED_ORDER_BY_COLUMNS = %w(created_at due_date status)

    HEADER_COLUMNS = %w(title assigned_to status due_date created_at parent_id planned_effort planned_start_date planned_end_date workspace_id display_id).deep_freeze

    PARENT_ENTITY_HEADER_COLUMNS = %i(parent_id)

    QUICK_ACTION_PARAMS = %i(id assign value sub_value include)
    ALLOWED_QUICK_ACTION_FIELDS = %w(agent_group status)
    BULK_UPDATE_PARAMS = %i(ids status owner_id group_id notify_before workspace_id)
    BULK_ACTION_LIMIT = 30
    VALID_PARENT_TYPES_CNT_FOR_UPDATE = 1

    ATTACHMENT_LIMIT_MIN = 1
    ATTACHMENT_LIMIT_MAX = 10

    TABLE_UI_COLUMNS = [
      {name: :display_id, key: :human_display_id, label: 'Task Display Id', position: 1, selected: true, column: 'display_id', fixed: true},
      {name: :title, key: :title, label: 'itil.it_tasks.title', position: 1, selected: true, column: 'title', fixed: true},
      {name: :assigned_to, key: 'agent.name', label: 'itil.it_tasks.assigned', position: 2, selected: true, column: 'owner_id'},
      {name: :status, key: :status_name, label: 'itil.it_tasks.status', position: 3, selected: true, column: 'status'},
      {name: :due_date, key: :due_date, label: 'itil.it_tasks.due_date', position: 4, selected: true, column: 'due_date'},
      {name: :created_at, key: :created_at, label: 'custom_reports.ticket.field.created_at_date', position: 5, selected: true, column: 'created_at'},
      {name: :parent_id, key: :taskable_human_display_id, label: 'cmdb.ci_type.parent', position: 6, selected: true, column: 'parent_id'}
    ].freeze

    WORKLOAD_TABLE_UI_COLUMNS = [
      {name: :planned_start_date, key: :planned_start_date, label: 'workload-management.fields.planned_start_date', selected: false, position: 7, column: 'planned_start_date'},
      {name: :planned_end_date, key: :planned_end_date, label: 'workload-management.fields.planned_end_date', selected: false, position: 8, column: 'planned_end_date'},
      {name: :planned_effort, key: :planned_effort, label: 'workload-management.fields.planned_effort', selected: false, position: 9, column: 'planned_effort'}
    ].freeze

    WORKSPACE_UI_COLUMNS = [
      {name: :workspace_id, key: :workspace_id, label: 'itil.task.workspaces', selected: false, position: 10, association: :workspace, column: 'workspace_id'}
    ]
  end
end
