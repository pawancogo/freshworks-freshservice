module Itil::ProblemConstants

  OPEN = 1
  CHANGE_REQUESTED = 2
  CLOSED = 3

  KNOWN_ERROR = 1

  DEFAULT_STATUSES = {OPEN => "open", CHANGE_REQUESTED => "change_requested", CLOSED => "closed"}

  NON_CUSTOMIZABLE_SLA_STATUS = [OPEN, CLOSED]

  RESOLVED_STATUSES = [CLOSED]

  PROBLEM_MODEL = "Itil::Problem".freeze

  STATUS_CATEGORY_MAPPING = { OPEN => :open, CLOSED => :done }

  DEFAULT_SLA_TIMER = {
    OPEN => :on,
    CHANGE_REQUESTED => :on,
    CLOSED => :off
  }

  IMPACT = [
                  [ :low,    'low' ,         1 ],
                  [ :medium, 'medium',       2 ],
                  [ :high,   'high' ,        3 ]
           ]

  IMPACT_NAMES_BY_KEY = Hash[IMPACT.map { |i| [i[2], i[1]] }]
  IMPACT_KEYS_BY_TOKEN = Hash[IMPACT.map { |i| [i[0], i[2]] }]
  IMPACT_NAMES_BY_SYMBOL = Hash[IMPACT.map { |i| [i[0], i[1]] }]
  IMPACT_KEYS_BY_NAME = Hash[IMPACT.map { |i| [i[1], i[2]] }]
  IMPACT_TOKEN_BY_KEY = Hash[IMPACT.map { |i| [i[2], i[0]] }]

  STATUSES = [
                  [ :open,              'itil.problem.status.open',               1 ],
                  [ :change_requested,  'itil.problem.status.change_requested',   2 ],
                  [ :closed,            'itil.problem.status.closed',             3 ]
             ]

  # STATUS_NAMES_BY_KEY = Hash[*STATUSES.map { |i| [i[2], i[1]] }.flatten]
  # STATUS_KEYS_BY_TOKEN = Hash[*STATUSES.map { |i| [i[0], i[2]] }.flatten]

  PRIORITIES = [
                  [ :low,       'low',         1 ],
                  [ :medium,    'medium',      2 ],
                  [ :high,      'high',        3 ],
                  [ :urgent,    'urgent',      4 ]
               ]
  PRIORITY_NAMES_BY_KEY = Hash[PRIORITIES.map { |i| [i[2], i[1]] }]
  PRIORITY_KEYS_BY_TOKEN = Hash[PRIORITIES.map { |i| [i[0], i[2]] }]
  PRIORITY_KEYS_BY_NAME = Hash[PRIORITIES.map { |i| [i[1], i[2]] }]
  PRIORITY_TOKEN_BY_KEY = Hash[PRIORITIES.map { |i| [i[2], i[0]] }]

  ANALYSIS = [
                  [ :problem_cause,     'itil.problem.types.problem_cause',         1 ],
                  [ :problem_impact,    'itil.problem.types.problem_impact',        2 ],
                  [ :problem_symptom,   'itil.problem.types.problem_symptom',       3 ]
             ]

  ANALYSIS_OPTIONS = ANALYSIS.map { |i| [i[0], i[1]] }
  ANALYSIS_NAMES_BY_KEY = Hash[ANALYSIS.map { |i| [i[2], i[1]] }]
  ANALYSIS_KEYS_BY_TOKEN = Hash[ANALYSIS.map { |i| [i[0], i[2]] }]
  ANALYSIS_KEYS_BY_NAME = Hash[ANALYSIS.map { |i| [i[0], i[1]] }]
  ANALYSIS_TOKEN_BY_KEY = Hash[ANALYSIS.map { |i| [i[2], i[0]] }]

  SOLUTIONS = [
                 [:solution,       "itil.problem.solution.permanent",     1],
                 [:workaround,     "itil.problem.solution.workaround",    2]
              ]

  # SOLUTION_OPTIONS = SOLUTIONS.map { |i| [i[0], i[1]] }
  # SOLUTION_OPTIONS_BY_KEY = Hash[SOLUTIONS.map { |i| [i[0], i[1]] }]
  SOLUTION_NAMES_BY_KEY = Hash[SOLUTIONS.map { |i| [i[2], i[1]] }]
  SOLUTION_KEYS_BY_TOKEN = Hash[SOLUTIONS.map { |i| [i[0], i[2]] }]
  SOLUTION_TOKEN_BY_KEY = Hash[SOLUTIONS.map { |i| [i[2], i[0]] }]

  DEFAULT_COLUMNS =  [
    [ :status,              'status',   :numeric],
    [ :owner_id,        'owner_id',   :dropdown],
    [ :known_error,     'known_error', :numeric]
  ]

  DEFAULT_COLUMNS_KEYS_BY_TOKEN = Hash[DEFAULT_COLUMNS.map { |i| [i[0], i[2]] }]

  DEFAULT_COLUMNS_FILTER_ORDER = [ :owner_id, :requester_id, :group_id, :created_at, :impact, :known_error, :status, :priority, :department_id]
  DEFAULT_COLUMNS_FILTER_ORDER_ESM = [:workspace_id] | DEFAULT_COLUMNS_FILTER_ORDER
  DEFAULT_COLUMNS_FILTER =  [
    [ :status,              'status',           :dropdown],
    [ :owner_id,            'owner_id',         :dropdown],
    [ :group_id,            'group_id',         :dropdown],
    [ :priority,            'priority',         :dropdown],
    [ :impact,              'impact',           :dropdown],
    [ :known_error,         'known_error',      :numeric],
    [ :created_at,          'created_at',       :created_at],
    [ :requester_id,        'requester',        :requester],
    [ :planned_start_date,  'planned_start_date', :time], # visible only on wlm enabled
    [ :planned_end_date,    'planned_end_date',   :time], # visible only on wlm enabled
    [ :planned,             'planned',          :boolean],
    [ :department_id,       'department',       :dropdown],
    [ :workspace_id, 'workspace', :dropdown]
  ]
  
  DEFAULT_COLUMNS_FILTER_OPTIONS = Hash[DEFAULT_COLUMNS_FILTER.map { |i| [i[0], i[1]] }]
  DEFAULT_COLUMNS_FILTER_BY_KEY = Hash[DEFAULT_COLUMNS_FILTER.map { |i| [i[2], i[1]] }]
  DEFAULT_COLUMNS_FILTER_KEYS_BY_TOKEN = Hash[DEFAULT_COLUMNS_FILTER.map { |i| [i[0], i[2]] }]

  KNOWN_ERROR_ARRAY = [
                  [ :knwon_error,   'known_error' ,         1 ]
           ]

  KNOWN_ERROR_ARRAY_NAMES_BY_KEY = Hash[KNOWN_ERROR_ARRAY.map { |i| [i[2], i[1]] }]
  KNOWN_ERROR_ARRAY_KEYS_BY_TOKEN = Hash[KNOWN_ERROR_ARRAY.map { |i| [i[0], i[2]] }]
  KNOWN_ERROR_ARRAY_NAMES_BY_SYMBOL = Hash[KNOWN_ERROR_ARRAY.map { |i| [i[0], i[1]] }]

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
    custom_text: { limit: Itil::ProblemField::GLOBAL_FIELD_LIMITS[:string], similar_fields: [:custom_dropdown, :nested_field, :nested_child] },
    custom_paragraph: { limit: Itil::ProblemField::GLOBAL_FIELD_LIMITS[:custom_paragraph] },
    custom_checkbox: { limit: Itil::ProblemField::GLOBAL_FIELD_LIMITS[:custom_checkbox] },
    custom_number: { limit: Itil::ProblemField::GLOBAL_FIELD_LIMITS[:custom_number] },
    custom_dropdown: { limit: Itil::ProblemField::GLOBAL_FIELD_LIMITS[:string], similar_fields: [:custom_text, :nested_field, :nested_child] },
    custom_date: { limit: Itil::ProblemField::GLOBAL_FIELD_LIMITS[:custom_date] },
    custom_decimal: { limit: Itil::ProblemField::GLOBAL_FIELD_LIMITS[:custom_decimal] },
    nested_field: { limit: Itil::ProblemField::GLOBAL_FIELD_LIMITS[:string], similar_fields: [:custom_dropdown, :custom_text, :nested_child] }
  }

  # def self.translate_status_name(status)
  #  I18n.t(STATUS_NAMES_BY_KEY[status])
  # end

  def self.analysis_names
    ANALYSIS.map { |i| [i[0], I18n.t(i[1])] }
  end

  def self.analysis_names_keys
    ANALYSIS.map { |i| i[0] }
  end

  def self.solution_names
    SOLUTIONS.map { |i| [i[0], I18n.t(i[1])] }
  end

  def self.translate_solution_name(key)
    I18n.t(SOLUTION_NAMES_BY_KEY[key])
  end

  def self.translate_priority_name(priority)
    I18n.t(PRIORITY_NAMES_BY_KEY[priority])
  end

  def self.translate_impact_name(impact)
    I18n.t(IMPACT_NAMES_BY_KEY[impact])
  end

  def self.impact_list
    IMPACT.map { |i| [I18n.t(i[1]), i[2]] }
  end

  def self.status_list
    STATUSES.map { |i| [I18n.t(i[1]), i[2]] }
  end
  
  def self.priorities_list
    PRIORITIES.map { |i| [I18n.t(i[1]), i[2]] }
  end
  
  def self.priorities_list_name
    PRIORITIES.map { |i| [i[2],I18n.t(i[1])] }
  end

  def self.impact_list_name
    IMPACT.map { |i| [i[2],I18n.t(i[1])] }
  end

  def self.known_error_list_name
    KNOWN_ERROR_ARRAY.map { |i| [i[2],I18n.t(i[1])] }
  end

  def self.api_priorities_list
    PRIORITIES.map { |i| {id: i[2], value: I18n.t(i[1])} }
  end

  def self.api_impact_list
    IMPACT.map { |i| {id: i[2], value: I18n.t(i[1])} }
  end

end
