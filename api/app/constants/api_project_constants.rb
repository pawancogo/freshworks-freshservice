module ApiProjectConstants

  CREATE_FIELDS = %w(title status priority start_date end_date description).freeze

  UPDATE_FIELDS = CREATE_FIELDS | %w(owner_id).freeze

  INDEX_FIELDS = %W(filter per_page page format version k).freeze

  TASK_INDEX_FIELDS = INDEX_FIELDS | %w(project_id id parent_id).freeze

  FILTER_VALUES = %w(all completed archived my_projects).freeze

  TASK_FILTER_VALUES = %w(all completed inprogress open overdue unassigned root).freeze

  TASK_FIELDS = %w(title start_date end_date owner_id description status)

  TASK_NOTIFY_STRING_FIELD = %w(notify)

  TASK_NOTIFY_HASH_FIELD = [notify: {}]

  TASK_CREATE_FIELDS = TASK_FIELDS | %w(parent_id)

end.freeze
