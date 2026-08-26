module Change::Filter

  DEFAULT_FILTER = "my_open"
  OPEN = 1
  PENDING = 4
  CLOSED = 6


  SELECTORS = [
    [:my_open,          'my_open' ],
    [:my_closed,        'my_closed' ],
    [:my_approved,      'my_approved' ],
    [:my_unapproved,    'my_unapproved' ],
    [:unassigned,       'unassigned' ],
    [:closed,           'closed' ],
    [:release_requested, 'release_requested' ],
    [:trash,            'trash' ],
    [:all,              'all_changes' ],
    [:deleted,            'trash' ],
  ]

  SELECTOR_NAMES = Hash[SELECTORS.map{ |v| [v[0], v[1]] }]
  def self.selector_names
    SELECTORS.map{ |v| [v[0], I18n.t("itil.change.list_views.#{v[1]}")] }
  end

  def translate_selector_name(selector)
    I18n.t("itil.change.list_views.#{SELECTOR_NAMES[selector]}")
  end

  DEFAULT_SORT        = :created_at
  DEFAULT_SORT_ORDER  = :desc

  SORT_FIELDS = [
    [ :created_at , "date_created"  ],
    [ :updated_at , "last_modified" ],
    [ :priority   , "priority"      ],
    [ :status     , "status"        ]
  ]

  SORT_FIELDS_V2 = %w(created_at updated_at priority status subject requester_name change_type_name department_name risk impact planned_start_date planned_end_date approval_status_name workspace_name change_window_name requester_location_name requester_vip due_by category sub_category item_category).freeze

  SORT_SQL_BY_KEY = Hash[SORT_FIELDS.map { |i| [i[0], i[0]] }]
  # SORT_FIELD_OPTIONS = SORT_FIELDS.map { |i| [i[1], i[0]] }

  PORTAL_SORT_FIELDS_BY_KEY = SORT_SQL_BY_KEY.slice(:created_at, :updated_at)

  CUSTOM_LOOKUP = 'custom_lookup'.freeze
  BIGINT = 'bigint'.freeze
  STRING = 'string'.freeze

  def self.sort_field_options
    SORT_FIELDS.map { |i| [I18n.t("tickets_filter.sort_fields.#{i[1]}"), i[0]] }
  end

  def self.portal_sort_field_options
    PORTAL_SORT_FIELDS_BY_KEY.map { |i| [I18n.t("support.changes.sort_fields.#{i[0]}"), i[0]] }
  end

  def self.fetch_sort_options(context = Account.current)
    SORT_FIELDS_V2 + custom_field_sort_options(context)
  end

  def self.custom_field_sort_options(context = Account.current)
    custom_fields = []
    context.all_change_fields_from_cache.each do |field|
      next if field.is_default_field? || ::Itil::ApiChangeConstants::SORTABLE_CUSTOM_FIELDS_TYPES.exclude?(field.field_type.to_sym)
      option = (field.field_type == CUSTOM_LOOKUP) ? field.column_name.sub(BIGINT, STRING) : field.column_name
      custom_fields << option
    end
    custom_fields
  end

  SORT_ORDER_FIELDS = [
    [ :asc, "asc"   ],
    [ :desc, "desc"  ]
  ]
  SORT_ORDER_FIELDS_BY_KEY  = Hash[SORT_ORDER_FIELDS.map { |i| [i[0], i[0]] }]
  # SORT_ORDER_FIELDS_OPTIONS = SORT_ORDER_FIELDS.map { |i| [i[1], i[0]] }
  def self.sort_order_field_options
    SORT_ORDER_FIELDS.map { |i| [I18n.t("tickets_filter.sort_fields.#{i[1]}"), i[0]] }
  end

  DEFAULT_VISIBLE_FILTERS = %w(my_open unassigned closed release_requested deleted all monitored_by)

  def self.default_views_without_spam_delete
    DEFAULT_VISIBLE_FILTERS.map { |i| { id: i, name: I18n.t("itil.change.list_views.#{i}"), default: true } unless i.eql?('deleted') || i.eql?('spam') }.compact
  end

  # to render filter form
  MOBILE_FILTER_OPTIONS = [
    :default_change_type,
    :default_risk,
    :default_priority,
    :default_status
  ]

  ESM_MOBILE_FILTER_OPTIONS = [
    :default_workspace,
    :default_change_type,
    :default_risk,
    :default_priority,
    :default_status
  ]

  def default_views
    DEFAULT_VISIBLE_FILTERS.map { |i| { id: i, name: I18n.t("itil.change.list_views.#{i}"), default: true } }
  end
  module_function :default_views

  def self.filter_records(filter, requester_id, department_ids = [])
    conditions = load_conditions
    to_ret = department_filter_scope(requester_id, department_ids).where(conditions[filter]) unless conditions[filter].nil?
    to_ret
  end

  def self.default_scope
    eval "Itil::Change"
  end

  protected

  def self.load_conditions
    {
      all_changes: ["deleted = ?", false],
      my_unclosed: ["status != ? and deleted = ?", CLOSED, false],
      my_closed:   ["status = ? and deleted = ?", CLOSED, false]
    }
  end

  def self.department_filter_scope(requester_id, department_ids)
    if department_ids.present?
      default_scope.where(department_id: department_ids)
    else
      default_scope.where(requester_id: requester_id)
    end
  end
end
