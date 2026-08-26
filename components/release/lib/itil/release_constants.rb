module Itil::ReleaseConstants

  OPEN = 1
  ONHOLD = 2
  INPROGRESS = 3
  INCOMPLETE = 4
  COMPLETED = 5

  DEFAULT_STATUSES = {OPEN => "open", ONHOLD => "onhold", INPROGRESS => "inprogress", INCOMPLETE => "incomplete", 
                      COMPLETED => "completed"}


  RESOLVED_STATUSES = [COMPLETED]

  STATUS_CATEGORY_MAPPING = {OPEN => :open, COMPLETED => :done}
  STATUSES = [
                [ :open,   'itil.release.status.open',            1 ],
                [ :onhold,  'itil.release.status.onhold' ,        2 ],
                [ :inprogress, 'itil.release.status.inprogress',  3 ],
                [ :incomplete,  'itil.release.status.incomplete', 4 ],
                [ :complete,  'itil.release.status.completed',    5 ]
              ]

  # STATUS_NAMES_BY_KEY = Hash[*STATUSES.map { |i| [i[2], i[1]] }.flatten]
  # STATUS_KEYS_BY_TOKEN = Hash[*STATUSES.map { |i| [i[0], i[2]] }.flatten]

  PRIORITIES = [
                  [ :low,       'itil.release.priority.low',         1 ],
                  [ :medium,    'itil.release.priority.medium',      2 ],
                  [ :high,      'itil.release.priority.high',        3 ],
                  [ :urgent,    'itil.release.priority.urgent',      4 ]
               ]
  PRIORITY_NAMES_BY_KEY = Hash[PRIORITIES.map { |i| [i[2], i[1]] }]
  PRIORITY_KEYS_BY_TOKEN = Hash[PRIORITIES.map { |i| [i[0], i[2]] }]
  PRIORITY_KEYS_BY_NAME = Hash[PRIORITIES.map { |i| [i[1], i[2]] }]
  PRIORITY_TOKEN_BY_KEY = Hash[PRIORITIES.map { |i| [i[2], i[0]] }]


  RELEASE_TYPES = [
              [ :minor,    'itil.release.release_type.minor',     1 ] ,
              [ :standard, 'itil.release.release_type.standard',  2 ] ,
              [ :major,    'itil.release.release_type.major' ,    3 ] ,
              [:emergency, 'itil.release.release_type.emergency', 4 ]

          ]

  TYPE_NAMES_BY_KEY = Hash[RELEASE_TYPES.map { |i| [i[2], i[1]] }]
  TYPE_KEYS_BY_TOKEN = Hash[RELEASE_TYPES.map { |i| [i[0], i[2]] }]
  TYPE_NAMES_BY_SYMBOL = Hash[RELEASE_TYPES.map { |i| [i[0], i[1]] }]
  TYPE_TOKEN_BY_KEY =  Hash[RELEASE_TYPES.map { |i| [i[2], i[0]] }]

  ANALYSIS = [
    [ :build_plan,       'itil.release.types.build_plan',      1 ],
    [ :test_plan,        'itil.release.types.test_plan',       2 ]
  ]

  ANALYSIS_OPTIONS = ANALYSIS.map { |i| [i[0], i[1]] }
  ANALYSIS_NAMES_BY_KEY = Hash[ANALYSIS.map { |i| [i[2], i[1]] }]
  ANALYSIS_KEYS_BY_TOKEN = Hash[ANALYSIS.map { |i| [i[0], i[2]] }]
  ANALYSIS_KEYS_BY_NAME = Hash[ANALYSIS.map { |i| [i[0], i[1]] }]
  ANALYSIS_TOKEN_BY_KEY = Hash[ANALYSIS.map { |i| [i[2], i[0]] }]

  DEFAULT_COLUMNS =  [
    [ :status,              'status',   :numeric],
    [ :owner_id,        'owner_id',   :dropdown],
    [ :release_type,         'release_type',     :dropdown]
  ]

  DEFAULT_COLUMNS_KEYS_BY_TOKEN = Hash[DEFAULT_COLUMNS.map { |i| [i[0], i[2]] }]

  DEFAULT_COLUMNS_FILTER_ORDER = [ :owner_id, :requester_id, :group_id, :created_at, :release_type, :status, :priority, :department_id]
  DEFAULT_COLUMNS_FILTER_ORDER_ESM = [:workspace_id] | DEFAULT_COLUMNS_FILTER_ORDER
  DEFAULT_COLUMNS_FILTER =  [
    [ :status,              'status',           :dropdown],
    [ :owner_id,            'owner_id',         :dropdown],
    [ :group_id,            'group_id',         :dropdown],
    [ :priority,            'priority',         :dropdown],
    [ :release_type,        'release_type',     :dropdown],
    [ :created_at,          'created_at',       :created_at],
    [ :requester_id,        'requester',        :requester],
    [ :planned_start_date,  'planned_start_date', :time],
    [ :planned_end_date,    'planned_end_date',   :time],
    [ :planned,             'planned',          :boolean],
    [ :department_id,       'department',       :dropdown],
    [ :workspace_id, 'workspace', :dropdown]
  ]
  
  DEFAULT_COLUMNS_FILTER_OPTIONS = Hash[DEFAULT_COLUMNS_FILTER.map { |i| [i[0], i[1]] }]
  DEFAULT_COLUMNS_FILTER_BY_KEY = Hash[DEFAULT_COLUMNS_FILTER.map { |i| [i[2], i[1]] }]
  DEFAULT_COLUMNS_FILTER_KEYS_BY_TOKEN = Hash[DEFAULT_COLUMNS_FILTER.map { |i| [i[0], i[2]] }]

  LOCAL_WORKSPACE_FIELDS_LIMIT = {
    custom_text: { limit: Itil::CustomFormField::CHAR_DROP_DOWN_LIMIT, similar_fields: [:custom_dropdown, :nested_field, :nested_child] },
    custom_paragraph: { limit: Itil::CustomFormField::TEXT_FIELDS_LIMIT },
    custom_checkbox: { limit: Itil::CustomFormField::CHECKBOX_FIELDS_LIMIT },
    custom_number: { limit: Itil::CustomFormField::NUMBER_FIELDS_LIMIT },
    custom_dropdown: { limit: Itil::CustomFormField::CHAR_DROP_DOWN_LIMIT, similar_fields: [:custom_text, :nested_field, :nested_child] },
    custom_date: { limit: Itil::CustomFormField::DATE_FIELDS_LIMIT },
    custom_decimal: { limit: Itil::CustomFormField::DECIMAL_FIELDS_LIMIT },
    nested_field: { limit: Itil::CustomFormField::CHAR_DROP_DOWN_LIMIT, similar_fields: [:custom_text, :custom_dropdown, :nested_child] }
  }

  GLOBAL_WORKSPACE_FIELDS_LIMIT = {
    custom_text: { limit: Itil::ReleaseField::GLOBAL_FIELD_LIMITS[:string], similar_fields: [:custom_dropdown, :nested_field, :nested_child] },
    custom_paragraph: { limit: Itil::ReleaseField::GLOBAL_FIELD_LIMITS[:custom_paragraph] },
    custom_checkbox: { limit: Itil::ReleaseField::GLOBAL_FIELD_LIMITS[:custom_checkbox] },
    custom_number: { limit: Itil::ReleaseField::GLOBAL_FIELD_LIMITS[:custom_number] },
    custom_dropdown: { limit: Itil::ReleaseField::GLOBAL_FIELD_LIMITS[:string], similar_fields: [:custom_text, :nested_field, :nested_child] },
    custom_date: { limit: Itil::ReleaseField::GLOBAL_FIELD_LIMITS[:custom_date] },
    custom_decimal: { limit: Itil::ReleaseField::GLOBAL_FIELD_LIMITS[:custom_decimal] },
    nested_field: { limit: Itil::ReleaseField::GLOBAL_FIELD_LIMITS[:string], similar_fields: [:custom_dropdown, :custom_text, :nested_child] }
  }

  # TODO: Once ember release is enabled for all customers, remove this and update the string in translation file
  ACCEPTED_ACTIVITY_DESCRIPTIONS = %w[itil.activities.task.assigned.long itil.activities.task.assigned_to_nobody.long itil.activities.task.reassigned.long].freeze

 # def self.translate_status_name(status)
 #   I18n.t(STATUS_NAMES_BY_KEY[status])
 # end

 def self.analysis_names
   ANALYSIS.map { |i| [i[0], I18n.t(i[1])] }
 end

 def self.translate_priority_name(priority)
   I18n.t(PRIORITY_NAMES_BY_KEY[priority])
 end

 def self.translate_release_type(release_type)
   I18n.t(TYPE_NAMES_BY_KEY[release_type])
 end

 def self.status_list
  STATUSES.map { |i| [I18n.t(i[1]), i[2]] }
 end

 def self.priorities_list
  PRIORITIES.map { |i| [I18n.t(i[1]), i[2]] }
 end

 def self.release_type_list
  RELEASE_TYPES.map { |i| [I18n.t(i[1]), i[2]] }
 end

 def self.api_priorities_list
  PRIORITIES.map { |i| {id: i[2], value: I18n.t(i[1])} }
 end

 def self.api_release_type_list
  RELEASE_TYPES.map  { |i| {id: i[2], value: I18n.t(i[1])} }
 end

 def self.priorities_list_name
  PRIORITIES.map { |i| [i[2],I18n.t(i[1])] }
 end

 def self.release_type_list_name
  RELEASE_TYPES.map { |i| [i[2],I18n.t(i[1])] }
 end

  def self.analysis_names_keys
    analysis_names.each_with_object([]) { |name, result| result.push(name[0]) }
  end
end
