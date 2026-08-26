# frozen_string_literal: true
module Task
  module FilterConstants
    extend self

    MODEL_NAME = 'Itil::ItTask'
    DEFAULT_VISIBLE_TASK_FILTERS = %w( my_tasks my_group_tasks my_ticket_tasks my_problem_tasks my_change_tasks my_release_tasks all_ticket_tasks all_problem_tasks all_change_tasks all_release_tasks).freeze
    DEFAULT_VISIBLE_NON_ITIL_TASK_FILTERS = %w( my_tasks my_group_tasks my_ticket_tasks all_ticket_tasks).freeze
    AUTOCOMPLETE_LIMIT = 25
    PARENT_MODULE_MAPPING = [
      [5, 'Helpdesk::Ticket', :ticket],
      [6, 'Itil::Change', :change],
      [7, 'Itil::Problem', :problem],
      [8, 'Itil::Release', :release],
      [101, 'Freshrelease::Projects', :projects]
    ]

    TASK_DEFAULT_FILTERING_FIELDS = %w(status owner_id group_id workspace_id taskable_type parent_owner_id parent_group_id parent_status_id parent_workspace_id due_date created_at planned_start_date planned_end_date taskable_id)

    TASK_FILTERING_WORKSPACE_FIELDS = %i(workspace_id parent_workspace_id)

    QUERY_HASH_CONDITION_TYPES = %w(default custom_field)

    OPERATORS_LIST = %w(is is_in is_greater_than due_by_op in_the_last in_the_next)

    TIME_RANGE_SUPPORTED_OPERATOR = 'is_greater_than'

    TIME_RANGE_CONTAINER = 'time'

    DUE_BY_CONTAINER = 'due_by'

    TIME_RANGE_SUPPORTED_DEFAULT_FIELDS = %w(created_at planned_start_date planned_end_date due_date)

    ARRAY_SUPPORTED_OPERATORS = %w(is_in)

    TASK_VIEW_PRIVILEGES = %i(manage_tickets view_problems view_changes view_releases view_projects)

    DEFAULT_FIELD_NAME_WITH_CONTAINER = [
      [:status, :dropdown],
      [:owner_id, :dropdown],
      [:group_id, :dropdown],
      [:workspace_id, :dropdown],
      [:taskable_type, :dropdown],
      [:parent_owner_id, :dropdown],
      [:parent_group_id, :dropdown],
      [:parent_status_id, :dropdown],
      [:parent_workspace_id, :dropdown],
      [:taskable_id, :dropdown],
      [:due_date, :due_by],
      [:created_at, :created_at],
      [:planned_start_date, :time],
      [:planned_end_date, :time]
    ]

    DEFAULT_COLUMN_NAME_BY_CONTAINER = Hash[DEFAULT_FIELD_NAME_WITH_CONTAINER.map { |i| [i[0], i[1]] }]

    TASK_PARENT_MAPPING_ID_BY_MODEL = Hash[PARENT_MODULE_MAPPING.map { |i| [i[0], i[1]] }]
    TASK_PARENT_MAPPING_ID_BY_KEY = Hash[PARENT_MODULE_MAPPING.map { |i| [i[0], i[2]] }]
    TASK_PARENT_MAPPING_KEY_BY_ID = Hash[PARENT_MODULE_MAPPING.map { |i| [i[2], i[0]] }]
    TASK_PARENT_MAPPING_KEY_BY_MODEL = Hash[PARENT_MODULE_MAPPING.map { |i| [i[2], i[1]] }]

    FILTER_PERMITTED_FIELDS = %i(name order_by order_type per_page visibility group_id query_hash workspace_id)

    FILTER_ALL_PARENT_TYPES = 0

    TASK_DEFAULT_PARENT_DROPDOWN_FIELDS_KEYS = [
      { value: 'parent_status_id', name_key: 'dashboard.widget.task.parent_status', default: true },
      { value: 'parent_group_id', name_key: 'dashboard.widget.task.parent_group', default: true },
      { value: 'parent_owner_id', name_key: 'dashboard.widget.task.parent_owner', default: true },
      { value: 'parent_workspace_id', name_key: 'dashboard.widget.task.parent_workspace', default: true }
    ].freeze

    TASK_DEFAULT_DROPDOWN_FIELDS_KEYS = [
      { value: 'status', name_key: 'dashboard.widget.task.status', default: true },
      { value: 'group_id', name_key: 'dashboard.widget.task.group', default: true }
    ].freeze

    PARENT_FIELD_MAPPING = {
      'parent_workspace_id' => 'workspace_id',
      'parent_group_id' => 'group',
      'parent_owner_id' => 'agent',
      'parent_status_id' => 'status'
    }.freeze

    def parent_mapping_id_by_model
      Hash[WorkspaceStrategies::Helpers::Task.fetch('parent_module_mapping').map { |i| [i[0], i[1]] }]
    end

    def parent_mapping_id_by_key
      Hash[WorkspaceStrategies::Helpers::Task.fetch('parent_module_mapping').map { |i| [i[0], i[2]] }]
    end

    def parent_mapping_key_by_id
      Hash[WorkspaceStrategies::Helpers::Task.fetch('parent_module_mapping').map { |i| [i[2], i[0]] }]
    end

    def parent_mapping_key_by_model
      Hash[WorkspaceStrategies::Helpers::Task.fetch('parent_module_mapping').map { |i| [i[2], i[1]] }]
    end

    def autocomplete_fields
      %w(taskable_id).tap do |arr|
        arr.push('workspace_id', 'parent_workspace_id') if Account.current.msp_ws_multi_select?
      end
    end
  end
end
