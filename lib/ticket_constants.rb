module TicketConstants

  DEPARTMENT_ID_COLUMN = :department_id_value

  CHAT_SOURCES = { :snapengage =>  "snapengage.com", :olark => "olark.com"}

  BUSINESS_HOUR_CALLER_THREAD = "business_hour"

  OUT_OF_OFF_SUBJECTS = [ "away from the office", "out of office", "away from office", "mail delivery failed", "returning your reply to service desk message", "vacation" ]

  # For preventing non-agents from updating inaccessible ticket attibutes
  SUPPORT_PROTECTED_ATTRIBUTES = [ "email", "requester_id", "source", "spam", "deleted" ]

  FD_PROPS = { status: :status_name, priority: :priority_name, due_by: :due_by, responder_id: :responder_id, group_id: :group_name, source: :source_name }

  # DATE_RANGE_CSV = 31

  WORKSPACE_ID = 2 # Hardcoded for now. should be removed once workspace column migration is done

  FILTER_ME_AGENT = 0
  FILTER_UNASSIGNED_AGENT = -1
  FILTER_UNRESOLVED_STATUS = 0

  SOURCES = [
    [ :phone, 'phone', 3 ],
    [ :email, 'email', 1 ],
    [ :portal, 'portal_key', 2 ],
    [ :chat, 'chat', 4 ],
    [ :feedback_widget, 'feedback_widget', 5 ],
    [ :yammer, 'yammer', 6],
    [ :aws_cloudwatch, 'aws_cloudwatch', 7],
    [ :pagerduty, 'pagerduty', 8],
    [ :'walk-up', 'walk-up', 9 ],
    [ :slack, 'slack', 10],
    [ :chatbot, 'chatbot', 11, :chat_bot],
    [ :workplace, 'workplace', 12],
    [ :onboarding, 'onboarding', 13, :employee_onboarding],
    [ :alerts, 'alerts', 14, :alert_management],
    [ :ms_teams, 'ms_teams', 15],
    [ :freshdesk, 'freshdesk', 16],
    [ :knowledge_cues, 'knowledge_cues', 17],
    [ :offboarding, 'offboarding', 18, :offboarding],
    [ :journey, 'journey', 19, :journeys],
    [ :firehydrant, 'firehydrant', 20], # Tickets from firehydrant
    [:gchat, 'gchat', 21]
  ]

  # Can be used to exclude sources which can be skipped during seeding
  SOURCE_EXCLUDE_LIST = [:freshdesk, :knowledge_cues, :firehydrant]
  SOURCE_LIST_AFTER_EXCLUSION = SOURCES.reject { |s| SOURCE_EXCLUDE_LIST.include?(s[0]) }

  SOURCE_OPTIONS = SOURCES.map { |i| [i[1], i[2]] }
  SOURCE_NAMES_BY_KEY = Hash[SOURCES.map { |i| [i[2], i[1]] }]
  SOURCE_KEYS_BY_TOKEN = Hash[SOURCES.map { |i| [i[0], i[2]] }]
  SOURCE_KEYS_BY_NAME = Hash[SOURCES.map { |i| [i[1], i[2]] }]
  SOURCE_TOKEN_BY_KEY = Hash[SOURCES.map { |i| [i[2], i[0]] }]
  OUTBOUND_EMAIL_SOURCES = SOURCES.each_with_object({}) { |arr, hash| hash[arr[2]] = arr[1].humanize.upcase }

  PRIORITIES = [
    [ :low,       'low',         1,    '#7ebf00' ],
    [ :medium,    'medium',      2,    '#008ff9' ],
    [ :high,      'high',        3,    '#ffb613' ],
    [ :urgent,    'urgent',      4,    '#de0000' ]
  ]

  PRIORITY_OPTIONS = PRIORITIES.map { |i| [i[1], i[2]] }
  PRIORITY_NAMES_BY_KEY = Hash[PRIORITIES.map { |i| [i[2], i[1]] }]
  PRIORITY_KEYS_BY_TOKEN = Hash[PRIORITIES.map { |i| [i[0], i[2]] }]
  PRIORITY_KEYS_BY_NAME = Hash[PRIORITIES.map { |i| [i[1], i[2]] }]
  PRIORITY_TOKEN_BY_KEY = Hash[PRIORITIES.map { |i| [i[2], i[0]] }]
  PRIORITY_COLOR_BY_KEY = Hash[PRIORITIES.map { |i| [i[2], i[3]] }]

  TYPE = [
    [ :how_to,    'how_to',          1 ],
    [ :incident,  'incident',        2 ],
    [ :problem,   'problem',         3 ],
    [ :f_request, 'f_request',       4 ],
    [ :lead,      'lead',            5 ]
  ]

  TYPE_OPTIONS = TYPE.map { |i| [i[1], i[2]] }
  TYPE_NAMES_BY_KEY = Hash[TYPE.map { |i| [i[2], i[1]] }]
  TYPE_KEYS_BY_TOKEN = Hash[TYPE.map { |i| [i[0], i[2]] }]
  TYPE_NAMES_BY_SYMBOL = Hash[TYPE.map { |i| [i[0], i[1]] }]

  DEFAULT_COLUMNS_ORDER = [ :workspace_id, :responder_id, :requester_id, DEPARTMENT_ID_COLUMN,
    :group_id, :created_at, :due_by, :frDueBy, :status, :priority, :urgency, :impact,
    :ticket_type, :source, "helpdesk_tags.name"
  ]

  LOCAL_WORKSPACE_FIELDS_LIMIT = {
    custom_text: { limit: Import::CustomField::NON_FLEXI_LIMITS[:custom_text][:standard] },
    custom_paragraph: { limit: Import::CustomField::NON_FLEXI_LIMITS[:custom_paragraph][:standard], special_limit: Import::CustomField::NON_FLEXI_LIMITS[:custom_paragraph][:special] },
    custom_checkbox:{ limit: Import::CustomField::CHECKBOX_FIELDS_LIMIT },
    custom_number: { limit: Import::CustomField::NUMBER_FIELDS_LIMIT },
    custom_dropdown: { limit: Import::CustomField::NEW_FLEXIFIELD_LIMITS[:dropdown], similar_fields: [:nested_field, :nested_child] },
    custom_multi_select_dropdown: { limit: Import::CustomField::NON_FLEXI_LIMITS[:custom_multi_select_dropdown], similar_fields: [:custom_multi_lookup] },
    custom_date: { limit: Import::CustomField::NEW_FLEXIFIELD_LIMITS[:date] },
    custom_decimal: { limit: Import::CustomField::DECIMAL_FIELDS_LIMIT },
    nested_field: { limit: Import::CustomField::NEW_FLEXIFIELD_LIMITS[:dropdown], similar_fields: [:custom_dropdown, :nested_child] },
    custom_content: { limit: Import::CustomField::NON_FLEXI_LIMITS[:custom_content] },
    custom_lookup: { limit: Import::CustomField::NON_FLEXI_LIMITS[:custom_lookup] },
    custom_multi_lookup: { limit: Import::CustomField::NON_FLEXI_LIMITS[:custom_multi_lookup], similar_fields: [:custom_multi_select_dropdown] },
    section: { limit: Import::CustomField::SECTION_LIMIT }
  }

  GLOBAL_WORKSPACE_FIELDS_LIMIT = {
    custom_text: { limit: Import::CustomField::GLOBAL_FIELD_LIMITS[:custom_text] },
    custom_paragraph: { limit: Import::CustomField::GLOBAL_FIELD_LIMITS[:custom_paragraph] },
    custom_checkbox: { limit: Import::CustomField::GLOBAL_FIELD_LIMITS[:custom_checkbox] },
    custom_number: { limit: Import::CustomField::GLOBAL_FIELD_LIMITS[:custom_number] },
    custom_dropdown: { limit: Import::CustomField::GLOBAL_FIELD_LIMITS[:custom_dropdown], similar_fields: [:nested_field, :nested_child] },
    custom_multi_select_dropdown: { limit: Import::CustomField::GLOBAL_FIELD_LIMITS[:custom_multi_select_dropdown], similar_fields: [:custom_multi_lookup] },
    custom_date: { limit: Import::CustomField::GLOBAL_FIELD_LIMITS[:custom_date] },
    custom_decimal: { limit: Import::CustomField::GLOBAL_FIELD_LIMITS[:custom_decimal] },
    nested_field: { limit: Import::CustomField::GLOBAL_FIELD_LIMITS[:nested_field], similar_fields: [:custom_dropdown, :nested_child] },
    custom_lookup: { limit: Import::CustomField::GLOBAL_FIELD_LIMITS[:custom_lookup] },
    custom_multi_lookup: { limit: Import::CustomField::GLOBAL_FIELD_LIMITS[:custom_multi_lookup], similar_fields: [:custom_multi_select_dropdown] },
    custom_content: { limit: Import::CustomField::GLOBAL_FIELD_LIMITS[:custom_content] }
  }

  DEFAULT_COLUMNS = [
    [ :workspace_id,        'Workspace',     :dropdown],
    [ :status,              'status',           :dropdown],
    [ :responder_id,        'responder_id',     :dropdown],
    [ :ticket_type,         'ticket_type',      :dropdown],
    [ :group_id,            'group_id',         :dropdown],
    [ :source,              'source',           :dropdown],
    [ :priority,            'priority',         :dropdown],
    [ :due_by,              'due_by',           :due_by],
    [ "helpdesk_tags.name", "tags",             :dropdown],
    [ "users.customer_id",  "customers",        :customer],
    [ :created_at,          "created_at",       :created_at],
    [ :requester_id,        'requester',        :requester],
    [ :planned_start_date, 'planned_start_date', :time],
    [ :planned_end_date, 'planned_end_date', :time],
    [ DEPARTMENT_ID_COLUMN, 'department', :dropdown],
    [:urgency, 'urgency', :dropdown],
    [:impact, 'impact', :dropdown],
    [:frDueBy, 'frDueBy', :frDueBy]

  ]

  DEFAULT_FIELDS = [
    :workspace_id, :responder_id, :requester_id, DEPARTMENT_ID_COLUMN,
    :group_id, :created_at, :due_by, :status, :priority, :urgency, :impact, :ticket_type, :source, "helpdesk_tags.name",
    :department_id, :category, :sub_category, :item_category, :custom_field
  ]

  DEFAULT_COLUMNS_OPTIONS = Hash[DEFAULT_COLUMNS.map { |i| [i[0], i[1]] }]
  DEFAULT_COLUMNS_BY_KEY = Hash[DEFAULT_COLUMNS.map { |i| [i[2], i[1]] }]
  DEFAULT_COLUMNS_KEYS_BY_TOKEN = Hash[DEFAULT_COLUMNS.map { |i| [i[0], i[2]] }]

  DUE_BY_TYPES = [
    [ :all_due,         'all_due',               1 ], # If modified, _auto_refresh.html.erb has to be modified.
    [ :due_today,       'due_today',             2 ], # By Shridar.
    [ :due_tomo,        'due_tomo',              3 ],
    [ :due_next_eight,  'due_next_eight',        4 ]
  ]

  DUE_BY_TYPES_OPTIONS = DUE_BY_TYPES.map { |i| [i[1], i[2]] }
  DUE_BY_TYPES_NAMES_BY_KEY = Hash[DUE_BY_TYPES.map { |i| [i[2], i[1]] }]
  DUE_BY_TYPES_KEYS_BY_TOKEN = Hash[DUE_BY_TYPES.map { |i| [i[0], i[2]] }]
  DUE_BY_TYPES_NAMES_BY_SYMBOL = Hash[DUE_BY_TYPES.map { |i| [i[0], i[1]] }]

  FR_DUE_BY_TYPES = [
    [ :all_due,         'all_due',               1 ],
    [ :due_today,       'fr_due_today',             2 ]
  ]

  FR_DUE_BY_TYPES_KEYS_BY_TOKEN = Hash[FR_DUE_BY_TYPES.map { |i| [i[0], i[2]] }]

  CUSTOM_DATE_FILTER = 4

  FILTER_TYPE = OpenStruct.new(
   TIME_FILTER: 'time_filter',
   ).freeze

  CREATED_BY_VALUES = [
    [ :thirt_days,    "thirt_days",   30 ],
    [ :seven_days,    "seven_days",    7 ],
    [ :twenty_four,   "twenty_four",   1 ],
    [ :custom_filter, "custom_filter", CUSTOM_DATE_FILTER ]
  ]

  CREATED_BY_KEYS_BY_TOKEN = Hash[CREATED_BY_VALUES.map { |i| [i[0], i[2]] }]

  CREATED_BY_KEYS_BY_VALUE = Hash[CREATED_BY_VALUES.map { |i| [i[2], i[0]] }]

  CREATED_WITHIN_VALUES = [
    [ :any_time,         'any_time',        "any_time"], # If modified, _auto_refresh.html.erb has to be modified.
    [ :five_minutes,     'five_minutes',            5 ], # By Shridar.
    [ :ten_minutes,      'fifteen_minutes',        15 ],
    [ :thirty_minutes,   'thirty_minutes',         30 ],
    [ :one_hour,         'one_hour',               60 ],
    [ :four_hour,        'four_hours',            240 ],
    [ :twelve_hour,      'twelve_hours',          720 ],
    [ :twentyfour_hour,  'twentyfour_hours',     1440 ],
    [ :today,            'today',             "today" ],
    [ :yesterday,        'yesterday',     "yesterday" ],
    [ :this_week,        'seven_days',         "week" ],
    [ :this_month,       'thirty_days',       "month" ],
    [ :two_months,       'two_months',   "two_months" ],
    [ :six_months,       'six_months',   "six_months" ],
    [ :set_date,         'set_date',       "set_date" ]
  ]

  PLANNED_DATE_VALUES = [
    [ :any_time,         'any_time',        "any_time"],
    [ :today,            'today',             "today" ],
    [ :yesterday,        'yesterday',     "yesterday" ],
    [ :this_week,        'seven_days',         "week" ],
    [ :this_month,       'thirty_days',       "month" ],
    [ :two_months,       'two_months',   "two_months" ],
    [ :six_months,       'six_months',   "six_months" ],
    [ :set_date,         'set_date',       "set_date" ]
  ]

  CREATED_AT_OPTIONS = CREATED_WITHIN_VALUES.map { |i| [i[2], i[1]] }

  STATES_HASH = {
    :closed_at => "closed_time",
    :resolved_at => "resolved_time",
    :created_at => "created_time"
  }

  CATEGORY_FIELDS = [:category, :sub_category, :item_category]

  CATEGORY_OPTIONS = {"category" => "category", "sub_category" => "sub_category", "item_category" => "item_category"}.deep_freeze

  ACTIVITY_HASH = {
    :status           =>"create_status_activity",
    :priority         =>"create_priority_activity",
    :source           => "create_source_activity",
    :group_id         => "create_group_activity",
    :deleted          => "create_deleted_activity",
    :responder_id     => "create_assigned_activity",
    :ticket_type      => "create_ticket_type_activity",
    :due_by           => "create_due_by_activity",
    :category         => "create_category_activity",
    :sub_category     => "create_sub_category_activity",
    :item_category    => "create_item_category_activity",
    :urgency          => "create_urgency_activity",
    :impact           => "create_impact_activity",
    :datetime_tc02    => "create_planned_start_date_activity",
    :datetime_tc03    => "create_planned_end_date_activity",
    :int_tc03         => "create_planned_effort_activity",
    DEPARTMENT_ID_COLUMN    => "create_department_activity"
  }

  REPORT_TYPE_HASH = {
    :helpdesk_received  => :created_at,
    :group_received     => :created_at,
    :agent_received     => :created_at,
    :customer_received  => :created_at,
    :helpdesk_resolved  => :"helpdesk_ticket_states.resolved_at",
    :group_resolved     => :"helpdesk_ticket_states.resolved_at",
    :agent_resolved     => :"helpdesk_ticket_states.resolved_at",
    :customer_resolved  => :"helpdesk_ticket_states.resolved_at",
    :department_received => :created_at, 
    :department_resolved => :"helpdesk_ticket_states.resolved_at"
  }
  # CC emails count
  MAX_EMAIL_COUNT = 50

  # Used in redis_display_id feature
  TICKET_START_DISPLAY_ID = -100000000
  TICKET_ID_LOCK_EXPIRY = 5 #5 seconds

  # Used in reports ETL
  VISIBILITY_MAPPING = {
    :active => 1,
    :deleted => 2,
    :spam => 3,
    :merged_ticket => 4
  }

  INC_SR_TYPES = ["Incident", "Service Request"].deep_freeze
  INC_SR_MI_TYPES = ["Incident", "Service Request", "Major Incident"].deep_freeze
  ALL_TICKET_TYPES = ["Incident", "Service Request", "Case", "Query", "Issue", "Request", "Major Incident"].deep_freeze

  INCIDENT = ALL_TICKET_TYPES[0]
  SERVICE_REQUEST = ALL_TICKET_TYPES[1]
  CASE = 'Case'.freeze
  QUERY = 'Query'.freeze
  ISSUE = 'Issue'.freeze
  REQUEST = 'Request'.freeze
  ALERT = 'Alert'.freeze
  MAJOR_INCIDENT = "Major Incident".freeze

  ESM_TICKET_TYPES_BY_NAME = {
    INCIDENT => 1,
    SERVICE_REQUEST => 2,
    ALERT => 3,
    CASE => 4,
    QUERY => 5,
    ISSUE => 6,
    REQUEST => 7,
    MAJOR_INCIDENT => 8
  }

  IT_WORKSPACE_TYPES = {
    INCIDENT => 1,
    SERVICE_REQUEST => 2,
    ALERT => 3,
    MAJOR_INCIDENT => 8
  }

  ESSENTIAL_TICKET_BY_NAME = {
    CASE => 4,
    QUERY => 5,
    ISSUE => 6,
    REQUEST => 7
  }

  ESSENTIAL_TICKET_TYPES = ESSENTIAL_TICKET_BY_NAME.keys

  ESM_TICKET_TYPES = ESM_TICKET_TYPES_BY_NAME.keys

  INC_TYPES_BY_NAME = {
    INCIDENT => 1,
    ALERT => 3,
  }

  INC_TYPES = INC_TYPES_BY_NAME.keys

  SR_TYPES_BY_NAME = {
    SERVICE_REQUEST => 2,
    CASE => 4,
    QUERY => 5,
    ISSUE => 6,
    REQUEST => 7
  }

  TICKET_TYPES_PREFIX_MAPPING = {
    INCIDENT => 'INC',
    SERVICE_REQUEST => 'SR',
    MAJOR_INCIDENT => 'MI',
    ALERT => 'ALT',
    CASE => 'CASE',
    QUERY => 'QUERY',
    ISSUE => 'ISSUE',
    REQUEST => 'REQ'
  }

  URGENCIES = [
    [:low,    'low',    1],
    [:medium, 'medium', 2],
    [:high,   'high',   3]
  ]

  IMPACTS = [
    [:low,    'low',    1],
    [:medium, 'medium', 2],
    [:high,   'high',   3]
  ]

  ACCEPTABLE_DEFAULT_NESTED_FIELDS_ALIAS = [
    ["ticket_body_attributes","description_html"]
  ]
  ACCEPTABLE_CUSTOM_NESTED_FIELDS = [
    "custom_field"
  ]
  URGENCY_IMPACT = [:urgency, :impact]

  URGENCY_NAMES_BY_KEY = Hash[URGENCIES.map { |i| [i[2], i[1]] }]
  URGENCY_KEYS_BY_TOKEN = Hash[URGENCIES.map { |i| [i[0], i[2]] }]
  URGENCY_KEYS_BY_NAME = Hash[URGENCIES.map {|i| [i[1], i[2]] }]
  URGENCY_TOKEN_BY_KEY = Hash[URGENCIES.map { |i| [i[2], i[0]] }]

  IMPACT_NAMES_BY_KEY = Hash[IMPACTS.map { |i| [i[2], i[1]] }]
  IMPACT_KEYS_BY_NAME = Hash[IMPACTS.map {|i| [i[1], i[2]] }]
  IMPACT_KEYS_BY_TOKEN = Hash[IMPACTS.map { |i| [i[0], i[2]] }]
  IMPACT_TOKEN_BY_KEY = Hash[IMPACTS.map { |i| [i[2], i[0]] }]

  URGENCY_IMPACT_VALUES = {
    "#{URGENCY_KEYS_BY_TOKEN[:high]}_#{IMPACT_KEYS_BY_TOKEN[:high]}" => "#{PRIORITY_KEYS_BY_TOKEN[:urgent]}",
    "#{URGENCY_KEYS_BY_TOKEN[:medium]}_#{IMPACT_KEYS_BY_TOKEN[:high]}" => "#{PRIORITY_KEYS_BY_TOKEN[:high]}",
    "#{URGENCY_KEYS_BY_TOKEN[:low]}_#{IMPACT_KEYS_BY_TOKEN[:high]}" => "#{PRIORITY_KEYS_BY_TOKEN[:medium]}",
    "#{URGENCY_KEYS_BY_TOKEN[:high]}_#{IMPACT_KEYS_BY_TOKEN[:medium]}" => "#{PRIORITY_KEYS_BY_TOKEN[:high]}",
    "#{URGENCY_KEYS_BY_TOKEN[:medium]}_#{IMPACT_KEYS_BY_TOKEN[:medium]}" => "#{PRIORITY_KEYS_BY_TOKEN[:medium]}",
    "#{URGENCY_KEYS_BY_TOKEN[:low]}_#{IMPACT_KEYS_BY_TOKEN[:medium]}" => "#{PRIORITY_KEYS_BY_TOKEN[:low]}",
    "#{URGENCY_KEYS_BY_TOKEN[:high]}_#{IMPACT_KEYS_BY_TOKEN[:low]}" => "#{PRIORITY_KEYS_BY_TOKEN[:medium]}",
    "#{URGENCY_KEYS_BY_TOKEN[:medium]}_#{IMPACT_KEYS_BY_TOKEN[:low]}" => "#{PRIORITY_KEYS_BY_TOKEN[:low]}",
    "#{URGENCY_KEYS_BY_TOKEN[:low]}_#{IMPACT_KEYS_BY_TOKEN[:low]}" => "#{PRIORITY_KEYS_BY_TOKEN[:low]}"
  }

  CARD_VIEW = :card
  TABLE_VIEW = :table
  COMPACT_VIEW = :compact
  DEFAULT_VIEW_PREFERENCE = TABLE_VIEW
  VIEW_PREFERENCES = [CARD_VIEW,TABLE_VIEW]
  VIEW_PREFERENCES_EMBER = [TABLE_VIEW, COMPACT_VIEW]

  DEFAULT_VALUES_OF_FIELDS = Hash[
      priority: PRIORITY_KEYS_BY_TOKEN[:low],
      impact: IMPACT_KEYS_BY_TOKEN[:low],
      urgency: URGENCY_KEYS_BY_TOKEN[:low]
  ]

  DEFAULT_BOARDS = [
    ['my_board', 'boards.default.my_board']
  ].deep_freeze

  ASSOCIATE_CI_TO_TICKET = "associating_ci_to_ticket".freeze

  RECENT_NOTES_COUNT = 500
  GLOBAL_FIELD_TYPES = %w(custom_dropdown nested_field custom_number custom_decimal custom_date custom_checkbox nested_child)

  FF_CUSTOM_FIELDS = %w('custom_dropdown' 'nested_field' 'custom_checkbox' 'custom_date' 'custom_number' 'custom_decimal' 'custom_multi_lookup' 'custom_multi_select_dropdown').freeze

  TICKET_MODELS = %w(Helpdesk::Ticket Helpdesk::ArchivedDB::Ticket).freeze
  ARCHIVED_TICKET_MODEL = 'Helpdesk::ArchivedDB::Ticket'.freeze
  HELPDESK_TICKET_MODEL = 'Helpdesk::Ticket'.freeze
  REQUESTED_ITEM_MODEL = 'Catalog::RequestedItem'.freeze

  # DEFAULT_TABLE_UI_COLUMNS = TABLE_UI_COLUMNS.each_with_object({}){|column,res| res[column[:column]] = column[:position] if column[:selected]}.deep_freeze
  class << self
    URGENCY_IMPACT.each do |ticket_field|
      define_method("#{ticket_field}_names") do
        ticket_customizable_choices('agent_choices', ticket_field.to_s)
      end

      define_method("translate_#{ticket_field}_name") do |field|
        ticket_customizable_choices('agent_choices', ticket_field.to_s).detect { |i| i.last == field }&.first
      end

      define_method("#{ticket_field}_list") do
        Hash[ticket_customizable_choices('agent_choices', ticket_field.to_s).map { |i| [i.last, i.first] }]
      end

      define_method("#{ticket_field}_list_array") do
        ticket_customizable_choices('agent_choices', ticket_field.to_s).map { |i| [i.last, i.first] }
      end
    end

    def translate_priority_name(priority)
      ticket_customizable_choices('agent_choices', 'priority').detect { |f| f.last == priority }&.first
    end

    def priority_list
      Hash[ticket_customizable_choices('agent_choices', 'priority').map { |i| [i.last, i.first] }]
    end

    def max_email_count
      Account.current&.custom_cc_limit || MAX_EMAIL_COUNT
    end

    def priority_names
      ticket_customizable_choices('agent_choices', 'priority')
    end

    def translate_source_name(source)
      I18n.t(SOURCE_NAMES_BY_KEY[source])
    end

    def source_const
      SOURCES.reject {|s| (s[3].present? && !Account.current.features_included?(s[3])) }
    end

    def feature_sources
      { SOURCE_KEYS_BY_TOKEN[:chatbot] => :chat_bot,
        SOURCE_KEYS_BY_TOKEN[:onboarding] => :employee_onboarding,
        SOURCE_KEYS_BY_TOKEN[:offboarding] => :offboarding,
        SOURCE_KEYS_BY_TOKEN[:alerts] => :alert_management }.freeze
    end

    def source_list
      Hash[source_list_arr]
    end

    def source_list_arr
      source_const.map { |i| [i[2], I18n.t(i[1])] }
    end

    def source_names
      source_const.map { |i| [I18n.t(i[1]), i[2]] }
    end

    # usage - TicketConstants.source_names_hash
    # returns Hash, ex: {"Phone"=>3, "Email"=>1, "Portal"=>2, "Chat"=>4}
    def source_names_hash
      Hash[source_const.map { |i| [I18n.t(i[1]), i[2]] }]
    end

    def source_token(key)
      SOURCE_TOKEN_BY_KEY[key]
    end

    def due_by_list
      Hash[DUE_BY_TYPES.map { |i| [i[2], I18n.t(i[1])] }]
    end

    def fr_due_by_list
      Hash[FR_DUE_BY_TYPES.map { |i| [i[2], I18n.t(i[1])] }]
    end

    def created_within_list
      CREATED_WITHIN_VALUES.map { |i| [i[2], I18n.t(i[1])] }
    end

    def planned_date_within_list
      PLANNED_DATE_VALUES.map { |i| [i[2], I18n.t(i[1])] }
    end

    def api_priority_list(api_translate = true)
      TicketConstants.ticket_customizable_choices('agent_choices', 'priority', api_translate).collect do |priority|
        { id: priority[1], value: CGI.unescapeHTML(priority[0]) }
      end
    end

    def api_urgency_list(api_translate = true)
      TicketConstants.ticket_customizable_choices('agent_choices', 'urgency', api_translate).collect do |urgency|
        { id: urgency[1], value: CGI.unescapeHTML(urgency[0]) }
      end
    end

    def api_impact_list(api_translate = true)
      TicketConstants.ticket_customizable_choices('agent_choices', 'impact', api_translate).collect do |impact|
        { id: impact[1], value: CGI.unescapeHTML(impact[0]) }
      end
    end

    # This method is used for rendering field_options of "impact, urgency and priority". Sanitisation is handled in controller, before saving.
    def ticket_customizable_choices(choice, field_name, translate = true)
      field_choices = Account.current.global_workspace_from_cache.ticket_fields_from_cache.detect { |f| f.name == field_name }&.field_options&.dig(choice.to_sym) || {}
      const_get("#{field_name.upcase}_KEYS_BY_NAME").collect do |field_choice|
        if !field_choices.present?
          [(translate ? I18n.t(field_choice.first) : field_choice.first), field_choice.last ]
        else
          field_choices = field_choices.map { |key| key.stringify_keys }
          custom_field_choice = field_choices.detect { |choice| choice["option_id"] == field_choice.last }
          [ custom_field_choice.present? ? custom_field_choice["value"] : (translate ? I18n.t(field_choice.first) : field_choice.first), field_choice.last ]
        end
      end
    end

    def default_boards
      DEFAULT_BOARDS.map { |b| {id: b[0], name: I18n.t(b[1]), editable: false, default: true } }
    end

    def request_ticket_type?(type_name)
      SR_TYPES_BY_NAME.key?(type_name)
    end

    def type_prefixes_for_regex
      "(PRB|CHN|REL|#{TICKET_TYPES_PREFIX_MAPPING.values.join('|')})"
    end

    def business_sr_type_names
      SR_TYPES_BY_NAME.reject { |a| a if a.include?(SERVICE_REQUEST) }
    end
  end
end
