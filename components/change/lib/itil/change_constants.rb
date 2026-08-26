module Itil::ChangeConstants

  OPEN = 1
  PLANNING = 2
  APPROVAL = 3
  PENDING_RELEASE = 4
  PENDING_REVIEW = 5
  CLOSED = 6

  CHANGE_TYPE = "change_type".freeze
  ITIL_CHANGE_MODEL = 'Itil::Change'.freeze

  DEFAULT_STATUSES = {OPEN => "open", PLANNING => "planning", APPROVAL => "approval", PENDING_RELEASE => "pending_release", 
                      PENDING_REVIEW => "pending_review", CLOSED => "closed"}

  DEFAULT_SLA_TIMER = {
    OPEN => :on,
    PLANNING => :on,
    APPROVAL => :off,
    PENDING_RELEASE => :on,
    PENDING_REVIEW => :off,
    CLOSED => :off
  }.freeze

  NON_CUSTOMIZABLE_SLA_STATUS = [OPEN, CLOSED]

  STATUS_CATEGORY_MAPPING = { OPEN => :open, CLOSED => :done }

  RESOLVED_STATUSES = [CLOSED]

 	IMPACTS = [
                  [ :low,    'itil.change.impact.low' ,          1,   '#7ebf00' ],
                  [ :medium, 'itil.change.impact.medium',        2,   '#008ff9'],
                  [ :high,   'itil.change.impact.high' ,         3,   '#ffb613' ]
           ]
  IMPACT_TOKEN_BY_KEY = Hash[IMPACTS.map { |i| [i[2], i[0]] }]
  IMPACT_NAMES_BY_KEY = Hash[IMPACTS.map { |i| [i[2], i[1]] }]
  IMPACT_KEYS_BY_TOKEN = Hash[IMPACTS.map { |i| [i[0], i[2]] }]
  IMPACT_NAMES_BY_SYMBOL = Hash[IMPACTS.map { |i| [i[0], i[1]] }]
  IMPACT_COLORS_BY_SYMBOL = Hash[IMPACTS.map { |i| [i[0], i[3]] }]
  IMPACT_KEYS_BY_NAME = Hash[IMPACTS.map { |i| [i[1], i[2]] }]

  CHANGE_LIFECYCLE_MOBILE_ERROR_CODES = {
    'js_translations.change_lifecycle.pending_approvals': 'approval_status',
    'js_translations.change_lifecycle.complete_pending_tasks': 'itil_tasks::status',
  }


  # CC emails count
  MAX_EMAIL_COUNT = 50
  
  
   STATUSES = [
                   [ :open,             'itil.change.status.open',             1 ],
                   [ :planning,         'itil.change.status.planning' ,        2 ],
                   [ :approval,         'itil.change.status.approval' ,        3 ],
                   [ :pending_release,  'itil.change.status.pending_release' , 4 ],
                   [ :pending_review,   'itil.change.status.pending_review' ,  5 ],
                   [ :closed,           'itil.change.status.closed' ,          6 ]
               ]

  STATUS_NAMES_BY_KEY = Hash[STATUSES.map { |i| [i[2], i[0]] }]
  #@REV: the following constant is unused. to be removed, if not used. 
  STATUS_TRANSFORM_KEY_BY_ID = Hash[STATUSES.map { |i| [i[2], i[1]] }]
  # STATUS_KEYS_BY_TOKEN = Hash[*STATUSES.map { |i| [i[0], i[2]] }.flatten]

  TYPES = [
                  [ :minor,        'minor',        1,   '#7ebf00'] ,
                  [ :standard,     'standard' ,    2,   '#008ff9'] ,
                  [ :major,        'major' ,       3,   '#ffb613'] ,
                  [ :emergency,    'emergency' ,   4,   '#FF6347']
          ]
  TYPE_TOKEN_BY_KEY = Hash[TYPES.map { |i| [i[2], i[0]] }]
  TYPE_NAMES_BY_KEY = Hash[TYPES.map { |i| [i[2], i[1]] }]
  TYPE_KEYS_BY_TOKEN = Hash[TYPES.map { |i| [i[0], i[2]] }]
  TYPE_COLORS_BY_KEY = Hash[TYPES.map { |i| [i[0], i[3]] }]
  TYPE_KEYS_BY_NAME = Hash[TYPES.map { |i| [i[1], i[2]] }]

  ALL_TYPES = TYPES + 
                      [
                          [ :custom_type1, 'custom_type1', 5,   '#bf5600'] ,
                          [ :custom_type2, 'custom_type2', 6,   '#8043bf'] ,
                          [ :custom_type3, 'custom_type3', 7,   '#4f65c7'] ,
                          [ :custom_type4, 'custom_type4', 8,   '#be9929']
                      ]

  ALL_TYPES_COLOR_CODE_HASH = Hash[ALL_TYPES.map { |i| [i[2], i[3]] }]

  PRIORITIES = [
                  [ :low,       'low',         1,   '#7ebf00' ],
                  [ :medium,    'medium',      2,   '#008ff9' ],
                  [ :high,      'high',        3,   '#ffb613' ],
                  [ :urgent,    'urgent',      4,   '#FF6347' ]
                ]
  PRIORITY_NAMES_BY_KEY = Hash[PRIORITIES.map { |i| [i[2], i[1]] }]
  PRIORITY_KEYS_BY_TOKEN = Hash[PRIORITIES.map { |i| [i[0], i[2]] }]
  PRIORITY_KEYS_BY_NAME = Hash[PRIORITIES.map { |i| [i[1], i[2]] }]
  PRIORITY_TOKEN_BY_KEY = Hash[PRIORITIES.map { |i| [i[2], i[0]] }]
  PRIORITY_COLOR_BY_KEY = Hash[PRIORITIES.map { |i| [i[0],i[3]] }]

  RISKS = [
                  [ :low,       'low',         1,   '#7ebf00'],
                  [ :medium,    'medium',      2,   '#008ff9'],
                  [ :high,      'high',        3,   '#ffb613'],
                  [ :very_high, 'very_high',   4,   '#FF6347']
          ]

  RISK_NAMES_BY_KEY = Hash[RISKS.map { |i| [i[2], i[1]] }]
  RISK_KEYS_BY_TOKEN = Hash[RISKS.map { |i| [i[0], i[2]] }]
  RISK_KEYS_BY_NAME = Hash[RISKS.map { |i| [i[1], i[2]] }]
  RISK_TOKEN_BY_KEY = Hash[RISKS.map { |i| [i[2], i[0]] }]
  RISK_COLOR_BY_KEY = Hash[RISKS.map { |i| [i[0], i[3]] }]

  ANALYSIS = [
    [ :change_reason,    'itil.change.types.change_reason',     1 ],
    [ :change_impact,    'itil.change.types.change_impact',     2 ],
    [ :change_plan,      'itil.change.types.change_plan',       3 ],
    [ :backout_plan,     'itil.change.types.backout_plan',      4 ]
  ]

  ANALYSIS_LIST = ANALYSIS.map { |i| i[0] }
  ANALYSIS_OPTIONS = ANALYSIS.map { |i| [i[0], i[1]] }
  ANALYSIS_NAMES_BY_KEY = Hash[ANALYSIS.map { |i| [i[2], i[1]] }]
  ANALYSIS_KEYS_BY_TOKEN = Hash[ANALYSIS.map { |i| [i[0], i[2]] }]
  ANALYSIS_KEYS_BY_NAME = Hash[ANALYSIS.map { |i| [i[1], i[2]] }]
  ANALYSIS_TOKEN_BY_KEY = Hash[ANALYSIS.map { |i| [i[2], i[0]] }]
  ANALYSIS_TOKEN_BY_NAME = Hash[ANALYSIS.map { |i| [i[1], i[0]] }]
  ANALYSIS_FIELD_LABELS = Hash[ANALYSIS.map { |i| [i[0], I18n.with_locale(:en) { I18n.t(i[1]) }] }].freeze

  ASSOCIATION_FREEZE_CONFIG = {:change_reason=>-1, :change_impact=>-2, :change_plan=>-3, :backout_plan=>-4}
  APPROVAL_FREEZE_CONFIG = {
    new_approval: ['itil.change.additional_config.new_approval', -5]
  }
  
  DEFAULT_COLUMNS =  [
    [ :status,              'status',   :numeric],
    [ :owner_id,        'owner_id',   :dropdown],
    [ :approval_status, 'approval_status', :numeric]
  ]

  DEFAULT_COLUMNS_KEYS_BY_TOKEN = Hash[DEFAULT_COLUMNS.map { |i| [i[0], i[2]] }]
  
  DEFAULT_COLUMNS_FILTER_ORDER = [ :owner_id,:requester_id, :group_id, :created_at,  :approval_status, :impact, :risk, :status, :priority, :change_type, :department_id, :planned_start_date, :planned_end_date, :change_window_id]
  DEFAULT_COLUMNS_FILTER_ORDER_ESM = [:workspace_id] | DEFAULT_COLUMNS_FILTER_ORDER

  DEFAULT_COLUMNS_FILTER =  [
    [ :status,              'status',             :dropdown],
    [ :owner_id,            'owner_id',           :dropdown],
    [ :group_id,            'group_id',           :dropdown],
    [ :priority,            'priority',           :dropdown],
    [ :impact,              'impact',             :dropdown],
    [ :risk,                'risk',               :dropdown],
    [ :change_type,         'change_type',        :dropdown],
    [ :created_at,          'created_at',         :created_at],
    [ :requester_id,        'requester',          :requester],
    [ :approval_status,    'approval_status',     :dropdown],
    [ :department_id,       'department',         :dropdown],
    [ :planned_start_date,  'planned_start_date', :time],
    [ :planned_end_date,    'planned_end_date',   :time],
    [ :planned,             'planned',          :boolean],
    [ :change_window_id,    'change_window_id',   :dropdown],
    [ :workspace_id, 'workspace', :dropdown]

  ]

  DEFAULT_COLUMNS_FILTER_OPTIONS = Hash[DEFAULT_COLUMNS_FILTER.map { |i| [i[0], i[1]] }]
  DEFAULT_COLUMNS_FILTER_BY_KEY = Hash[DEFAULT_COLUMNS_FILTER.map { |i| [i[2], i[1]] }]
  DEFAULT_COLUMNS_FILTER_KEYS_BY_TOKEN = Hash[DEFAULT_COLUMNS_FILTER.map { |i| [i[0], i[2]] }]
  DEFAULT_EDITABLE_FIELDS = [:status, :risk, :change_type, :change_window, :change_window_id, :priority , :impact , :planned_start_date, :planned_end_date].freeze
  FIELD_TYPES_FOR_CUSTOMIZABLE_CHOICES = %w(default_priority default_impact default_change_type default_risk )

  DATE_COLUMNS_FOR_ITIL_CHANGE_REPORTS = [:"itil_change_states.planning_at", :"itil_change_states.assigned_at", 
    :"itil_change_states.approval_at", :"itil_change_states.pending_review_at", :"itil_change_states.pending_release_at", 
    :"itil_change_states.closed_at"]

  CENTRAL_METHOD_MAP = {priority: :priority_name, impact: :impact_name, change_type: :change_type, risk: :risk_type_name}.freeze

  ALLOWED_AGENT_COLLISION_FIELDS = %w(change_id item_ids planned_start_date planned_end_date)

  D42_ALLOWED_AGENT_COLLISION_FIELDS = [ :devices, :resources, :assets, :business_services ]

  ALLOWED_DEVOPS_FILTERS = %w(devops_entities)

  LOCAL_WORKSPACE_FIELDS_LIMIT = {
    custom_text: { limit: Itil::CustomFormField::CHAR_DROP_DOWN_LIMIT, similar_fields: [:custom_dropdown, :nested_field, :nested_child] },
    custom_paragraph: { limit: Itil::CustomFormField::TEXT_FIELDS_LIMIT },
    custom_checkbox: { limit: Itil::CustomFormField::CHECKBOX_FIELDS_LIMIT },
    custom_number: { limit: Itil::CustomFormField::NUMBER_FIELDS_LIMIT },
    custom_dropdown: { limit: Itil::CustomFormField::CHAR_DROP_DOWN_LIMIT, similar_fields: [:custom_text, :nested_field, :nested_child] },
    custom_multi_select_dropdown: { limit: Itil::CustomFormField::MS_FIELD_LIMIT, similar_fields: [:custom_multi_lookup] },
    custom_date: { limit: Itil::CustomFormField::DATE_FIELDS_LIMIT },
    custom_decimal: { limit: Itil::CustomFormField::DECIMAL_FIELDS_LIMIT },
    nested_field: { limit: Itil::CustomFormField::CHAR_DROP_DOWN_LIMIT, similar_fields: [:custom_text, :custom_dropdown, :nested_child] },
    custom_content: { limit: Import::CustomField::NON_FLEXI_LIMITS[:custom_content] },
    custom_lookup: { limit: Itil::CustomFormField::LF_FIELD_LIMIT },
    custom_multi_lookup: { limit: Itil::CustomFormField::MS_FIELD_LIMIT, similar_fields: [:custom_multi_select_dropdown] }
  }

  GLOBAL_WORKSPACE_FIELDS_LIMIT = {
    custom_text: { limit: Itil::ChangeField::GLOBAL_FIELD_LIMITS[:string], similar_fields: [:custom_dropdown, :nested_field, :nested_child] },
    custom_paragraph: { limit: Itil::ChangeField::GLOBAL_FIELD_LIMITS[:custom_paragraph] },
    custom_checkbox: { limit: Itil::ChangeField::GLOBAL_FIELD_LIMITS[:custom_checkbox] },
    custom_number: { limit: Itil::ChangeField::GLOBAL_FIELD_LIMITS[:custom_number] },
    custom_dropdown: { limit: Itil::ChangeField::GLOBAL_FIELD_LIMITS[:string], similar_fields: [:custom_text, :nested_field, :nested_child] },
    custom_multi_select_dropdown: { limit: Itil::ChangeField::GLOBAL_FIELD_LIMITS[:multiselect], similar_fields: [:custom_multi_lookup] },
    custom_date: { limit: Itil::ChangeField::GLOBAL_FIELD_LIMITS[:custom_date] },
    custom_decimal: { limit: Itil::ChangeField::GLOBAL_FIELD_LIMITS[:custom_decimal] },
    nested_field: { limit: Itil::ChangeField::GLOBAL_FIELD_LIMITS[:string], similar_fields: [:custom_dropdown, :custom_text, :nested_child] },
    custom_lookup: { limit: Itil::ChangeField::GLOBAL_FIELD_LIMITS[:custom_lookup] },
    custom_multi_lookup: { limit: Itil::ChangeField::GLOBAL_FIELD_LIMITS[:multiselect], similar_fields: [:custom_multi_select_dropdown] }
  }

  def self.analysis_names(workspace: Account.current)
    planning_info = []
    i = 0
    workspace.change_planning_fields_from_cache.each do |pf|
      name = pf.is_default_field? ? pf.name : pf.name[0..pf.name.rindex('_')-1]
      planning_info << [name, pf.label, i+=1]
    end
    planning_info
  end

  def self.analysis_names_hash(workspace: Account.current)
    {}.tap { |h| workspace.change_planning_fields_from_cache.each { |x| h[x.name] = x.label } }
  end

  def self.analysis_names_keys
    analysis_names.each_with_object([]) { |name, result| result.push(name[0]) }
  end

  def self.translate_impact_name(impact)
   I18n.t(IMPACT_NAMES_BY_KEY[impact])
  end

  def self.planning_details
    planning_details = []
    analysis_names(workspace: Workspace.current).each do |i|
      type = i[0].eql?(:backout_plan) ? 'change_backout' : i[0].to_s
      planning_details << ["{{change.#{i[0]}}}", Helpdesk::HtmlSanitizer.plain(i[1]), Helpdesk::HtmlSanitizer.plain(i[1]), type]
    end
    planning_details
  end

  # def self.translate_status_name(status)
  #  I18n.t(STATUS_NAMES_BY_KEY[status])
  # end

  def self.translate_priority_name(priority)
   I18n.t(PRIORITY_NAMES_BY_KEY[priority])
  end

  def self.translate_risk_type_name(risk)
   I18n.t(RISK_NAMES_BY_KEY[risk])
  end

  def self.translate_change_type(change_type)
    I18n.t(TYPE_NAMES_BY_KEY[change_type])
  end

  [:risk, :priority, :impact].each do |field_type|
    define_singleton_method "#{field_type}_list_for_admin" do |account = Account.current|
      RequestStore.store["#{field_type}_choices".to_sym] ||= begin
        field_choices = account.change_fields_from_cache.detect { |f| f.name.eql?("#{field_type}") }&.get_options
        field_choices = Itil::ChangeConstants.safe_send("#{field_type}_hash") unless field_choices.present?
        field_choices.each { |item| item[:name] = item[:value] }
      end
    end

    define_singleton_method "#{field_type}_name" do |option_id|
      safe_send("#{field_type}_list_for_admin").detect { |type| type[:option_id] == option_id }[:value]
    end
  end

  def self.impact_list
    if Account.current.change_fields_rename?
      Itil::ChangeConstants.impact_list_for_admin.map { |m| [m[:value], m[:option_id]] }
    else
      IMPACTS.map { |i| [I18n.t(i[1]), i[2]] }
    end
  end
 
  def self.status_list
   STATUSES.map { |i| [I18n.t(i[1]), i[2]] }
  end

  def self.type_list
   TYPES.map { |i| [I18n.t(i[1]), i[2]] }
  end

  def self.priorities_list
    if Account.current.change_fields_rename?
      Itil::ChangeConstants.priority_list_for_admin.map { |m| [m[:value], m[:option_id]] }
    else
      PRIORITIES.map { |i| [I18n.t(i[1]), i[2]] }
    end
  end

  def self.risk_list
    if Account.current.change_fields_rename?
      Itil::ChangeConstants.risk_list_for_admin.map { |m| [m[:value], m[:option_id]] }
    else
      RISKS.map { |i| [I18n.t(i[1]), i[2]] }
    end
  end

  def self.priorities_list_name
    if Account.current.change_fields_rename?
      Itil::ChangeConstants.priority_list_for_admin.map { |m| [m[:option_id], m[:value]] }
    else
      PRIORITIES.map { |i| [i[2], I18n.t(i[1])] }
    end
  end

  def self.impact_list_name
    if Account.current.change_fields_rename?
      Itil::ChangeConstants.impact_list_for_admin.map { |m| [m[:option_id], m[:value]] }
    else
      IMPACTS.map { |i| [i[2], I18n.t(i[1])] }
    end
  end

  def self.risk_list_name
    if Account.current.change_fields_rename?
      Itil::ChangeConstants.risk_list_for_admin.map { |m| [m[:option_id], m[:value]] }
    else
      RISKS.map { |i| [i[2], I18n.t(i[1])] }
    end
  end

  def self.change_type_list_name
    TYPES.map { |i| [i[2],I18n.t(i[1])] }
  end

  %w[risk priority impact].each do |field_type|
    define_singleton_method "#{field_type}_hash" do
      const_get(field_type.pluralize.upcase).map do |field_data|
        {}.tap do |field_hash|
          field_hash[:option_id] = field_data[2]
          field_hash[:value] = I18n.t(field_data[0])
        end
      end
    end
  end

  def self.types_hash
    TYPES.map do |type_data|
      {}.tap do |type_hash|
        type_hash[:option_id] = type_data[2]
        type_hash[:value] = I18n.t(type_data[0])
        type_hash[:enabled] = true
      end
    end
  end

  def self.change_type_details
    ALL_TYPES.map do |type_data|
      {}.tap do |type_hash|
        type_hash[:option_id] = type_data[2]
        type_hash[:value] = I18n.t(type_data[0])
        type_hash[:enabled] = (type_data[2] <= 4)
      end
    end
  end

  def self.all_change_type_list_name
    ALL_TYPES.map { |i| I18n.t(i[1]) }
  end

  def self.approval_status_list_name
    Itil::Approval::APPROVALS_STATUSES.map { |i| [i[2], Itil::Approval::translate_approval_name(i[1])] unless i[2].eql?(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded]) }.compact
  end

  # This method can be used to fetch the translated values of the selected approval statuses passed as parameter with ID
  def self.approval_status_list_name_for(selected_statues = [:approved, :rejected, :cancelled])
    Itil::Approval::APPROVALS_STATUSES.select { |status_array| selected_statues.include?(status_array[0]) }.
      map { |status_array| [status_array[2], Itil::Approval::translate_approval_name(status_array[1])] }
  end

  def self.api_priorities_list(unescape_html = false)
    if Account.current.change_fields_rename?
      Itil::ChangeConstants.priority_list_for_admin.map { |type| {id: type[:option_id], value: unescape_html ? CGI.unescapeHTML(type[:value]) : type[:value] } }
    else
      PRIORITIES.map { |i| {id: i[2], value: I18n.t(i[1])} }
    end
  end

  def self.api_impact_list(unescape_html = false)
    if Account.current.change_fields_rename?
      Itil::ChangeConstants.impact_list_for_admin.map { |type| {id: type[:option_id], value: unescape_html ? CGI.unescapeHTML(type[:value]) : type[:value] } }
    else
      IMPACTS.map { |i| {id: i[2], value: I18n.t(i[1])} }
    end
  end

  def self.api_risk_list(unescape_html = false)
    if Account.current.change_fields_rename?
      Itil::ChangeConstants.risk_list_for_admin.map { |type| {id: type[:option_id], value: unescape_html ? CGI.unescapeHTML(type[:value]) : type[:value] } }
    else
      RISKS.map { |i| {id: i[2], value: I18n.t(i[1])} }
    end
  end
end
