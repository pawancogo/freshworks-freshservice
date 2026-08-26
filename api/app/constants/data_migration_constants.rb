# frozen_string_literal: true
module DataMigrationConstants
  MIGRATION_STATUS = {
      not_triggered: 0,
      scheduled: 1,
      in_progress: 2,
      completed: 3,
      failed: 4
  }.freeze

  MIGRATION_STATUS_BY_ID = MIGRATION_STATUS.invert.freeze
  MIGRATION_TYPE = {ticket: 1001, task: 1002}.freeze
  FILTER_PARAMS_FIELDS = [:source_workspace_id, :target_workspace_id, :module, :conditions, :filter].freeze
  SUPPORTED_MODULES = %w[ticket task].freeze
  PERMITTED_PARAMS = [:source_workspace_id, :target_workspace_id, :module, :count, :triggered_at, filter: [:value, [value: {}], :condition, :operator, :type, :datasource]].freeze
  FILTER_REJECT_FIELDS = ['workspace_id'].freeze
  OTHER_FILTER_FIELDS = {
      'created_at': I18n.t('filter_options.created_at'),
      'helpdesk_tags.name': I18n.t('filter_options.tags'),
  }.with_indifferent_access.freeze
  DEFAULT_FIELD_NAME_CHANGE = {requester: 'requester_id', agent: 'responder_id', department: 'department_id', group: 'group_id'}.freeze
  FIELD_NAME_CHANGE_INVERT = DEFAULT_FIELD_NAME_CHANGE.merge('department': 'department_id_value').invert.freeze
  FETCH_RESOLVED_STATUS_BY_MODULE = {ticket: Ticket::TicketField::TicketStatus::RESOLVED_STATUSES, task: Itil::ItTask::RESOLVED_STATUSES}
  FETCH_QUERY_FILTER_BY_MODULE = {ticket: Ticket::TicketFilterQueryHash, task: Task::TaskFilterQueryHash}

  EXPORT_CONSTANT_FIELDS = {
      'display_id' => 'Ticket ID',
      'requester_name' => 'Requester Name',
      'requester_info' => 'Requester Email',
      'created_at' => 'Created Time',
      'due_by' => 'Due by Time',
      'resolved_at' => 'Resolved Time',
      'closed_at' => 'Closed Time',
      'updated_at' => 'Last Updated Time',
      'first_response_time' => 'Initial Response Time',
      'time_tracked_hours' => 'Time Tracked',
      'first_res_time_bhrs' => 'First Response Time (in Hrs)',
      'resolution_time_bhrs' => 'Resolution Time (in Hrs)',
      'outbound_count' => 'Agent interactions',
      'inbound_count' => 'Customer interactions',
      'resolution_status' => 'Resolution Status',
      'first_response_status' => 'First Response Status',
      'ticket_tags' => 'Tags',
      'ticket_survey_results' => 'Survey Result',
      'approval_status_name' => 'Approval Status',
      'sub_category' => 'Sub-Category',
      'item_category' => 'Item'
  }.deep_freeze

  EXPORT_FIELD_ALIAS = {
      'agent' => 'responder_name',
      'status' => 'status_name',
      'priority' => 'priority_name',
      'source' => 'source_name',
      'department' => 'department_name',
      'group' => 'group_name',
      'urgency' => 'urgency_name',
      'impact' => 'impact_name',
      'display_id' => 'display_id',
      'assigned_to' => 'responder_name',
      'created_at_date' => 'created_at',
      'due_date' => 'due_by',
      'closed_at_date' => 'closed_at',
      'updated_at_date' => 'updated_at',
      'ticket_subject' => 'subject',
      'approval_status' => 'approval_status_name',
      'workspace_id' => 'workspace_name',
      'created_by' => 'created_by_name'
  }.deep_freeze

  TASK_COMMON_FILTER_FIELD_NAMES = %w[owner_id group_id status due_date planned_start_date planned_end_date]
  EXPORT_TICKET_EXCLUDED_FIELDS = %w[default_requester custom_content].deep_freeze
  CENTRAL_EVENT_SOURCES = {migration_tools: 1}.freeze
  MAX_RECORD_LIMIT_KEY = 'MAX_RECORD_LIMIT_KEY'.freeze
  DEFAULT_RECORD_LIMIT = 12000.freeze # Increased limit from 10k to 12k to handle ES lag data with a buffer
  FAILURE_WINDOW = 24.hours.to_i
  DATA_MIGRATION_BLOCK_THRESHOLD = 4.freeze
  CONDITION_LENGTH_LIMIT = 2000.freeze
end
