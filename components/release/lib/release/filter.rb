module Release::Filter

  DEFAULT_FILTER = "my_open"

  OPEN = 1
  ONHOLD = 2
  INPROGRESS = 3
  INCOMPLETE = 4
  COMPLETED = 5

  SELECTORS = [
    [:my_open,          'my_open' ],
    [:my_completed,     'my_completed' ],
    [:unassigned,       'unassigned' ],
    [:completed,        'completed' ],
    [:incomplete,       'incomplete' ],
    [:emergency,        'emergency' ],
    [:all,              'all_releases' ],
    [:trash,            'trash' ],
    [:deleted,          'trash' ],
  ]

  SELECTOR_NAMES = Hash[SELECTORS.map{ |v| [v[0], v[1]] }]
  def self.selector_names
    SELECTORS.map{ |v| [v[0], I18n.t("itil.release.list_views.#{v[1]}")] }
  end

  def translate_selector_name(selector)
    I18n.t("itil.release.list_views.#{SELECTOR_NAMES[selector]}")
  end

  DEFAULT_SORT        = :created_at
  DEFAULT_SORT_ORDER  = :desc

  SORT_FIELDS = [
    [ :created_at , "date_created"  ],
    [ :updated_at , "last_modified" ],
    [ :priority   , "priority"      ],
    [ :status     , "status"        ]
  ]

  SORT_SQL_BY_KEY    = Hash[SORT_FIELDS.map { |i| [i[0], i[0]] }]

  # SORT_FIELD_OPTIONS = SORT_FIELDS.map { |i| [i[1], i[0]] }
  def self.sort_field_options
    SORT_FIELDS.map { |i| [I18n.t("tickets_filter.sort_fields.#{i[1]}"), i[0]] }
  end

  SORT_FIELDS_V2 = %w(created_at updated_at priority status subject requester_name release_type_name department_name planned_start_date planned_end_date workspace_name category sub_category item_category).freeze

  def self.fetch_sort_options(context = Account.current)
    SORT_FIELDS_V2 + custom_field_sort_options(context)
  end

  def self.custom_field_sort_options(context = Account.current)
    custom_fields = []
    context.all_release_fields_from_cache.each do |field|
      next if field.is_default_field? || ::Itil::ApiReleaseConstants::SORTABLE_CUSTOM_FIELDS_TYPES.exclude?(field.field_type.to_sym)
      custom_fields << field.column_name
    end
    custom_fields
  end

  SORT_ORDER_FIELDS = [
    [ :asc     , "asc"   ],
    [ :desc    , "desc"  ]
  ]
  SORT_ORDER_FIELDS_BY_KEY  = Hash[SORT_ORDER_FIELDS.map { |i| [i[0], i[0]] }]

  # SORT_ORDER_FIELDS_OPTIONS = SORT_ORDER_FIELDS.map { |i| [i[1], i[0]] }
  def self.sort_order_field_options
    SORT_ORDER_FIELDS.map { |i| [I18n.t("tickets_filter.sort_fields.#{i[1]}"), i[0]] }
  end

  DEFAULT_VISIBLE_FILTERS = %w(my_open unassigned completed incomplete emergency all deleted monitored_by)

  def self.default_views_without_spam_delete
    DEFAULT_VISIBLE_FILTERS.map do |i|
      { id: i, name: I18n.t("itil.release.list_views.#{i}"), default: true } unless i.eql?('deleted')
    end.compact
  end

  def default_views
    DEFAULT_VISIBLE_FILTERS.map do |i|
      { id: i, name: I18n.t("itil.release.list_views.#{i}"), default: true }
    end
  end
  module_function :default_views
end
