# frozen_string_literal: true
module Itil::ApiItilConstants

  include Itil::ApiProblemConstants

  SHOW_FIELDS = %w(include).freeze
  INDEX_FILTER_FIELDS = %w(filter_name requester_id email updated_since).freeze
  CHANGE_TYPE_FIELD = %w(change_type).freeze
  PUBLIC_INDEX_FIELDS = CHANGE_TYPE_FIELD | %w(filter_name requester_id email order_by order_type updated_since ticket_id).freeze
  INDEX_FIELDS = PUBLIC_INDEX_FIELDS | %w(include).freeze
  SEARCH_FIELDS = %w(q type format version k).freeze
  EXPORT_FIELDS = [:format, :state_filter, :date_filter, :data_hash, :start_date, :end_date, :workspace_id, export_fields: {}, custom_fields: {}]
  ADVANCED_EXPORT_FIELDS = EXPORT_FIELDS + [:advanced_data_hash, advanced_data_hash: {}]
  DROP_FIELDS = %w(custom_dropdown nested_field nested_child custom_multi_select_dropdown custom_lookup custom_multi_lookup).freeze
  ALLOWED_INCLUDE_PARAMS = %w(stats)
  ALLOWED_PRIVATE_INCLUDE_PARAMS = %w(requester initiating_change_meta).freeze
  NO_PARAM_ROUTES = %w(restore destroy).freeze
  WORKSPACE_ID = %w(workspace_id).freeze
  MOVE_WORKSPACE_FIELDS = WORKSPACE_ID | %w(owner_id group_id).freeze
  MOVE_WS_FIELDS = MOVE_WORKSPACE_FIELDS | %w(ids).freeze
  USER_ID = %w(user_id).freeze
  ALLOWED_CONTENT_TYPE_FOR_ACTION = {create: [:json, :multipart_form], update: [:json, :multipart_form]}.freeze #same
  CATEGORY_OPTIONS = {"category" => "category", "sub_category" => "sub_category", "item_category" => "item_category"}.deep_freeze
  FIELD_MAPPINGS = { group: :group_id, owner_id: :agent_id, agent: :agent_id,  requester: :requester_id, email_config: :email_config_id,
                     department: :department_id}.merge!(CATEGORY_OPTIONS).freeze  #same
  ALLOWED_ACTIONS = [:update, :show, :restore, :destroy, :quick_assign, :adjacent_items, :get_adjacent_items].freeze
  PARENT_MAPPING = {"CHANGE" => "itil_changes", "PROBLEM" => "problems", "RELEASE" => "releases"}
  ITIL_LOAD_OBJECT_EXCEPT = [
    :create, :index, :filtered_index, :form_fields, :api_form_fields, :fetch_drop_down_values,
    :set_view_preference, :itil_search, :delete_forever, :pick_up, :assign_multiple,
    :delete_multiple, :restore_multiple, :empty_trash, :export, :move_ws, :detect_collision, :api_association_fields]
  #TODO including change window as well here in constant. Have to split it as a module specific constant.
  DEFAULT_FIELDS  = %w(default_agent default_group default_department default_change_window).freeze
  RELEASE_PLANNING_FIELDS = [test_plan: {}, build_plan:{}]
  RELEASE_PLANNING_FIELDS_ARRAY = ["test_plan", "build_plan"]
  RELEASE_ATTACH_PLAN = %w(test_plan_attachments build_plan_attachments)
  RELEASE_ARRAY_FIELDS =  %w(cc_emails attachments).freeze | RELEASE_ATTACH_PLAN
  RELEASE_PLANNING_DESCRIPTION = %w(build_plan_description test_plan_description).freeze
  RELEASE_FILTER = %w( my_open unassigned completed incompleted deleted all).freeze
  RELEASE_VALIDATABLE_DELEGATOR_ATTRIBUTES = %w(category sub_category item_category group_id owner_id department_id priority  subject planned_start_date work_start_date planned_end_date work_end_date status release_type).freeze
  RELEASE_BUILD_OBJECT_EXCEPT = %w(description planning_fields agent_id assets associated_change_ids custom_fields attachments test_plan_attachments build_plan_attachments)
  RELEASE_CREATE_FIELDS = [:group_id, :agent_id, :custom_fields, :department_id, :subject, :category, :sub_category, :item_category,
    :planned_start_date, :planned_end_date, :status, :priority, :impact, :risk, :release_type, :associated_change_ids, :assets] | RELEASE_ARRAY_FIELDS
  RELEASE_DESCRIPTION_STRING_FIELD = [:description]
  RELEASE_DESCRIPTION_HASH_FIELD = [description:{}]
  RELEASE_UPDATE_FIELDS =  RELEASE_CREATE_FIELDS |  RELEASE_ARRAY_FIELDS |  RELEASE_ATTACH_PLAN |  RELEASE_PLANNING_FIELDS
  RELEASE_DATE_FIELDS = %w(work_start_date work_end_date)
  RELEASE_WRAP_PARAMS = [:release, exclude: [], format: [:json, :multipart_form]].freeze
  CHANGE_WRAP_PARAMS = [:change, exclude: [], format: [:json, :multipart_form]].freeze
  CHANGE_FILTER = %w( my_open unassigned closed release_requested deleted all).freeze
  CHANGE_FILTER_V2 = CHANGE_FILTER | %w(monitored_by)
  CHANGE_ATTACHMENT = %w(attachments)
  CHANGE_SANITIZED_PLANNING_FIELDS = {"reason_for_change"=> "change_reason", "rollout_plan"=>"change_plan"}
  PLANNING_FIELD_SUPPORTED_FIELDS = %w(description description_html attachments shared_attachments)
  CHANGE_BUILD_OBJECT_EXCEPT = %w(description agent_id assets custom_fields cc_emails ).freeze | CHANGE_ATTACHMENT | TICKET_ASSOCIATION_FIELDS
  CHANGE_ARRAY_FIELDS = %w(cc_emails).freeze   
  CHANGE_FIELDS = %w(email requester_id group_id description agent_id custom_fields  department_id subject category sub_category item_category
  planned_start_date planned_end_date status priority impact risk change_type change_window_id assets skip_lifecycle_validation).freeze | TICKET_ASSOCIATION_FIELDS
  CHANGE_PRIVATE_FIELDS = %w(due_by manual_dueby).freeze
  CHANGE_FIELDS_FOR_ADMIN = %w(created_at updated_at).freeze
  
  CHANGE_VALIDATABLE_DELEGATOR_ATTRIBUTES = %w(category email requester_id sub_category item_category group_id owner_id department_id priority impact subject planned_start_date planned_end_date risk requester_id status change_type change_window_id due_by manual_dueby skip_lifecycle_validation).freeze
  TICKET_RELATED_MODULES = %w(PROBLEM CHANGE)
  ATTACHMENTS = %w(attachments cloud_attachments)
  SHARED_ATTACHMENTS = %w(shared_attachments)
  WORKSPACE_FIELD = %w(workspace_id)
  UNRESOLVED_STATUS_FILTER = '0'
  CLOUD_ATTACHMENTS = [cloud_attachments: [:attachment_url, :name, :provider]].deep_freeze

  SIDE_LOADING_PRIVATE_API = %w(requester)
  INCLUDE_PRELOAD_MAPPING = { 'requester' => :requester }

  PROBLEM_WRAP_PARAMS = [:problem, exclude: [], format: [:json, :multipart_form]].freeze

  JOURNEY_REQUEST_HEADER_COLUMNS = %w(display_id title type status requester owner start_date end_date requested_for)
  #ITIL TABLE UI CONSTANTS

  TABLE_VIEW = :table
  COMPACT_VIEW = :compact
  VIEW_PREFERENCES_EMBER = [TABLE_VIEW, COMPACT_VIEW]

  ITIL_COLUMNS_LIMIT = 20
  ITIL_BULK_ACTION_LIMIT = 30
  ITIL_BULK_ACTION_LIMIT_EXTENDED = 100
  MAX_ASSOCIATIONS_LIMIT = 50

  FILTER_TYPE = { default_change_filter: 5, default_release_filter: 6, default_problem_filter: 7, default_journey_request_filter: 15, default_journey_request_activity_filter: 16 }
  ITIL_AFTER_LOAD_OBJECT_EXCEPT = [
    :create, :index, :quick_assign, :form_fields, :api_form_fields, :filtered_index,
    :fetch_drop_down_values, :fetch_change_status_values, :set_view_preference, :itil_search,
    :move_workspace, :tabs, :delete_forever, :activities, :export_activities, :export, :quick_action,
    :pick_up, :assign_multiple, :delete_multiple, :restore_multiple, :empty_trash, :move_ws, :detect_collision, :refresh_impacted_services, :api_association_fields, :risk_analysis, :refresh_risk_analysis
  ].freeze

  FILTER_V2_PARAMS = %i(fallback advanced_query_hash).freeze
  ADVANCED_PUBLIC_PARAMS = %i(query view).freeze

  # Can be cleaned up once ember is GA, These constants are defined in module-specific files
  PROBLEM_TABLE_UI_COLUMNS = [
    {name: :requester, label: 'problem_fields.fields.requester', position: 1, selected: true, column: "requester_id",association: :requester},
    {name: :ticket_subject, label: 'problem_fields.fields.subject', position: 2, selected: true, column: "ticket_subject",fixed: true},
    {name: :display_id, label: 'problem_fields.fields.subject', position: 2, selected: true, column: "display_id", sideload: true},
    {name: :status, label:  'problem_fields.fields.status', position: 3, selected: true, column: "status",association: :itil_status},
    {name: :priority, label: 'problem_fields.fields.priority', position: 4, selected: true,column: "priority"},
    {name: :assigned_to, label: 'itil.ticket_fields.fields.assigned_to', position: 5, selected: true,column: "owner_id",association: [:responder,:group]},
    {name: :department_name, label: 'problem_fields.fields.department', position: 6, selected: true, association: :department, join:  "itil_departments", column: "itil_departments.name",
                              custom_label: 'problem_fields.fields.department_msp', custom_label_feature: :msp_plugin},
    {name: :created_at_date, label: 'custom_reports.ticket.field.created_at_date', selected: false, position: 7, column: "created_at"},
    {name: :due_date, label: 'problem_fields.fields.due_by', selected: false, position: 8, column: "due_by"},
    {name: :impact, label: 'problem_fields.fields.impact', selected: false, position: 9, column: "impact"}
  ].freeze

  PROBLEM_WORKLOAD_TABLE_UI_COLUMNS = [
    {name: :planned_start_date, label: 'problem_fields.fields.planned_start_date', selected: false, position: 10, column: "planned_start_date"},
    {name: :planned_end_date, label: 'problem_fields.fields.planned_end_date', selected: false, position: 11, column: "planned_end_date"},
    {name: :planned_effort, label: 'problem_fields.fields.planned_effort', selected: false, position: 12, column: "planned_effort"}
  ].freeze

  PROBLEM_WORKSPACE_TABLE_UI_COLUMNS = [
    {name: :workspace, label: 'problem_fields.fields.workspace_id', selected: false, position: 13, association: :workspace, column: 'workspaces.name'}
  ].freeze

  # Can be cleaned up once ember is GA, These constants are defined in module-specific files
  CHANGE_TABLE_UI_COLUMNS = [
    {name: :requester, label: 'change_fields.fields.requester', position: 1, selected: true, column: "requester_id",association: :requester},
    {name: :ticket_subject, label: 'change_fields.fields.subject', position: 2, selected: true, column: "ticket_subject",fixed: true},
    {name: :display_id, label: 'change_fields.fields.subject', position: 2, selected: true, column: "display_id", sideload: true},
    {name: :status, label:  'change_fields.fields.status', position: 3, selected: true, column: "status",association: :itil_status},
    {name: :change_type, label: 'change_fields.fields.change_type', position: 4, selected: false, column: "change_type"},
    {name: :priority, label: 'change_fields.fields.priority', position: 5, selected: true,column: "priority"},
    {name: :assigned_to, label: 'itil.ticket_fields.fields.assigned_to', position: 6, selected: true,column: "owner_id",association: [:responder,:group]},
    {name: :department_name, label: 'change_fields.fields.department', position: 7, selected: true, association: :department, join:  "itil_departments", column: "itil_departments.name",
                              custom_label: 'change_fields.fields.department_msp', custom_label_feature: :msp_plugin},
    {name: :created_at_date, label: 'custom_reports.ticket.field.created_at_date', selected: false, position: 8, column: "created_at"},
    {name: :risk, label: 'change_fields.fields.risk', selected: false, position: 8, column: "risk"},
    {name: :impact, label: 'change_fields.fields.impact', selected: false, position: 9, column: "impact"},
    {name: :planned_start_date, label: 'change_fields.fields.planned_start_date', selected: false, position: 10, column: "planned_start_date"},
    {name: :planned_end_date, label: 'change_fields.fields.planned_end_date', selected: false, position: 11, column: "planned_end_date"},
    {name: :status_approval, label: 'custom_reports.changes.approval_status', selected: false, position: 12, column: "approval_status" }
  ].deep_freeze

  JOURNEY_REQUEST_TABLE_UI_COLUMNS = [
    { name: :title, key: :title, label: 'journeys.fields.title', position: 1, sort_key: :title, is_sortable: true,
                    selected: true, column: 'title', filterable: true, fixed: true, frozen: false },
    { name: :type, key: :journeyTypeName, label: 'journeys.fields.type', position: 2, sort_key: :type, is_sortable: true,
                    selected: true, column: 'type', fixed: false, frozen: false },
    { name: :status, key: :statusLabelInfo, label: 'journeys.fields.status', position: 3, sort_key: :status, is_sortable: true,
                    selected: true, column: 'status', fixed: false, frozen: false },
    { name: :requester, key: :requester, label: 'journeys.fields.requester', position: 4, sort_key: :requester_name, is_sortable: true, fixed: true,
                    selected: true, column: 'requester', association: :requester, include: ['requester'], filterable: true, frozen: false },
    { name: :owner, key: :owner_id, label: 'journeys.fields.owner', position: 5, sort_key: :owner_id, is_sortable: false, selected: true,
                    fixed: false, column: 'owner_id', association: :owner, include: ['owner'], frozen: false },
    { name: :start_date, key: :created_at, label: 'journeys.fields.start_date', position: 6, sort_key: :created_at, is_sortable: true,
                    selected: true, fixed: false, column: 'created_at', frozen: false },
    { name: :end_date, key: :end_date, label: 'journeys.fields.end_date', sort_key: :end_date, is_sortable: true, selected: false,
                    fixed: false, column: 'end_date', frozen: false },
    { name: :requested_for, key: :requestedFor, label: 'journeys.fields.requested_for', sort_key: :requested_for_name,
                    is_sortable: true, selected: false, fixed: false,  column: 'requested_for_id', association: :requested_for, include: ['requested_for'], frozen: false }
  ].freeze

  CHANGE_WORKLOAD_TABLE_UI_COLUMNS = [
    {name: :planned_effort, label: 'change_fields.fields.planned_effort', selected: false, position: 13, column: "planned_effort"}
  ].freeze

  CHANGE_WORKSPACE_TABLE_UI_COLUMNS = [
    {name: :workspace, label: 'change_fields.fields.workspace_id', selected: false, position: 14, association: :workspace, column: 'workspace.name'}
  ].freeze

  # Can be cleaned up once ember is GA, These constants are defined in module-specific files
  RELEASE_TABLE_UI_COLUMNS = [
    {name: :requester, label: 'release_fields.fields.requester', position: 1, selected: true, column: "requester_id",association: :requester},
    {name: :ticket_subject, label: 'release_fields.fields.subject', position: 2, selected: true, column: "ticket_subject",fixed: true},
    {name: :display_id, label: 'release_fields.fields.subject', position: 2, selected: true, column: "display_id", sideload: true},
    {name: :status, label:  'release_fields.fields.status', position: 3, selected: true, column: "status",association: :itil_status},
    {name: :release_type, label: 'admin.observer_rule.release_type', position: 4, selected: true, column: "release_type"},
    {name: :priority, label: 'release_fields.fields.priority', position: 5, selected: true,column: "priority"},
    {name: :assigned_to, label: 'itil.ticket_fields.fields.assigned_to', position: 6, selected: true,column: "owner_id",association: [:responder,:group]},
    {name: :department_name, label: 'release_fields.fields.department', position: 7, selected: true, association: :department, join:  "itil_departments", column: "itil_departments.name",
                              custom_label: 'release_fields.fields.department_msp', custom_label_feature: :msp_plugin},
    {name: :created_at_date, label: 'custom_reports.ticket.field.created_at_date', selected: false, position: 8, column: "created_at"},
    {name: :planned_start_date, label: 'release_fields.fields.planned_start_date', selected: false, position: 9, column: "planned_start_date"},
    {name: :planned_end_date, label: 'release_fields.fields.planned_end_date', selected: false, position: 10, column: "planned_end_date"}
  ].freeze

  RELEASE_WORKSPACE_TABLE_UI_COLUMNS = [
    {name: :workspace, label: 'change_fields.fields.workspace_id', selected: false, position: 12, association: :workspace, column: 'workspaces.name'}
  ].freeze

  RELEASE_WORKLOAD_TABLE_UI_COLUMNS = [
    {name: :planned_effort, label: 'release_fields.fields.planned_effort', selected: false, position: 11, column: "planned_effort"}
  ].freeze

  ITIL_CATEGORY_FIELDS = [
    {name: :category, label: 'release_fields.fields.category', position: 13, selected: false, column: "category"},
    {name: :sub_category, label: 'release_fields.fields.sub_category', position: 14, selected: false, column: "sub_category"},
    {name: :item_category, label: 'release_fields.fields.item_category', position: 15, selected: false, column: "item_category"},
  ]

  ITIL_ALLOWED_QUICK_ASSIGN_FIELDS = ['agent','status', 'priority','group','agent_group'].deep_freeze

  PROBLEM_SELECTED_TABLE_UI_COLUMNS_AND_ASSOC = PROBLEM_TABLE_UI_COLUMNS.each_with_object({}){|column,res|
    next unless column[:selected]
  res[column[:name]] = [column[:column],column[:association]]}.deep_freeze

  CHANGE_SELECTED_TABLE_UI_COLUMNS_AND_ASSOC = CHANGE_TABLE_UI_COLUMNS.each_with_object({}){|column,res|
    next unless column[:selected]
  res[column[:name]] = [column[:column],column[:association]]}.deep_freeze

  RELEASE_SELECTED_TABLE_UI_COLUMNS_AND_ASSOC = RELEASE_TABLE_UI_COLUMNS.each_with_object({}){|column,res|
    next unless column[:selected]
  res[column[:name]] = [column[:column],column[:association]]}.deep_freeze

  PROBLEM_NON_CUSTOM_COLUMN_NAMES = (PROBLEM_TABLE_UI_COLUMNS  + ITIL_CATEGORY_FIELDS ).each_with_object({}){|k,res|
    res[k[:name]] = {column: k[:column]}
  res[k[:name]][:assoc] = k[:association] if k[:association]}.deep_freeze

  CHANGE_NON_CUSTOM_COLUMN_NAMES = (CHANGE_TABLE_UI_COLUMNS + ITIL_CATEGORY_FIELDS ).each_with_object({}) do |k, res|
    res[k[:name]] = {column: k[:column]}
  res[k[:name]][:assoc] = k[:association] if k[:association]
  end.deep_freeze

  RELEASE_NON_CUSTOM_COLUMN_NAMES = (RELEASE_TABLE_UI_COLUMNS  + ITIL_CATEGORY_FIELDS ).each_with_object({}){|k,res|
    res[k[:name]] = {column: k[:column]}
  res[k[:name]][:assoc] = k[:association] if k[:association]}.deep_freeze

  LINK = 'link'
  UNLINK = 'unlink'

  LINK_TYPE_CHANGE = 'change'
  LINK_TYPE_CHANGE_CAUSE = 'change_cause'
  CHANGE_FORM_FIELD_CLASS = %w(Itil::ChangeField).freeze
  REQUESTER_FIELD = 'requester'.freeze
  CHANGE_FORM_FIELD_CLASSES = (CHANGE_FORM_FIELD_CLASS + %w(Itil::ChangeAnalysisField)).freeze
  ITIL_ASSOCIATION_TYPES = {
    ticket: 'helpdesk_ticket',
    ticket_cause: 'helpdesk_ticket_cause',
    change: 'itil_change',
    change_cause: 'itil_change_cause',
    problem: 'itil_problem',
    journey_request: 'journey'
  }.freeze

  ASSOCIATION_BY_MODULE_TYPE = {
    'ticket' => 'tickets',
    'change' => 'itil_changes',
    'problem' => 'problems',
    'release' => 'releases'
  }.freeze

  MODULE_TYPE = 'module_type'
  TICKET_TYPE = 'ticket'
  TICKET_CAUSE_TYPE = 'ticket_cause'
  FILTER = 'filter'
  ASSOCIATED = 'associated'
  ARCHIVED = 'archived'
  LIST = 'list'
  ARCHIVED_TICKETS_CAUSED = 'archived_tickets_caused'
  ASSOCIATED_TICKETS_CAUSED = 'associated_tickets_caused'
  FILTER_VALUES = [ARCHIVED, LIST]
  CHANGE_FILTER_VALUES = FILTER_VALUES | [ARCHIVED_TICKETS_CAUSED, ASSOCIATED_TICKETS_CAUSED]
  CHANGE_LINK_MODULE_TYPES = [LINK_TYPE_CHANGE, LINK_TYPE_CHANGE_CAUSE]
  PICKLIST_FIELD_TYPES = %w(custom_multi_select_dropdown custom_dropdown nested_field nested_child).freeze
  ITIL_PLANNING_FIELDS = Set.new(%w[Itil::ChangeReason Itil::ChangeImpact Itil::ChangePlan Itil::BackoutPlan Itil::ChangeAnalysisPlan Itil::ProblemCause Itil::ProblemImpact Itil::ProblemSymptom]).freeze
end
