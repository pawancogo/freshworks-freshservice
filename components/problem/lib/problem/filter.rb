module Problem::Filter


 OPEN = 1
 CHANGE_REQUESTED = 2
 CLOSED = 3

 KNOWN_ERROR = 1

 DEFAULT_FILTER = "my_open"

  SELECTORS = [
    [:my_open,          "my_open"],
    [:unassigned,       "unassigned"],
    [:change_requested, "change_requested"],
    [:closed,           "closed"],
    [:trash,            "trash"],
    [:known_error,      "known_error"],
    [:all,              "all_problems"],
    [:deleted,          "trash"],

  ]

  SELECTOR_NAMES = Hash[SELECTORS]
  def self.selector_names
    SELECTORS.map{ |v| [v[0], I18n.t("itil.problem.list_views.#{v[1]}")] }
  end

  def translate_selector_name(selector)
    I18n.t("itil.problem.list_views.#{SELECTOR_NAMES[selector]}")
  end

  DEFAULT_SORT        = :created_at
  DEFAULT_SORT_ORDER  = :desc

  SORT_FIELDS = [
    [ :due_by     , "due_by"        ],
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

  SORT_ORDER_FIELDS = [
    [ :asc     , "asc"   ],
    [ :desc    , "desc"  ]
  ]
  SORT_ORDER_FIELDS_BY_KEY  = Hash[SORT_ORDER_FIELDS.map { |i| [i[0], i[0]] }]
  # SORT_ORDER_FIELDS_OPTIONS = SORT_ORDER_FIELDS.map { |i| [i[1], i[0]] }
  def self.sort_order_field_options
    SORT_ORDER_FIELDS.map { |i| [I18n.t("tickets_filter.sort_fields.#{i[1]}"), i[0]] }
  end

  DEFAULT_VISIBLE_FILTERS = %w( my_open unassigned change_requested closed deleted known_error all monitored_by)

  def self.default_views_without_spam_delete
    DEFAULT_VISIBLE_FILTERS.map do |i|
      next if i.eql?('deleted') || i.eql?('spam')
      {
        id: i,
        name: I18n.t("itil.problem.list_views.#{i}"),
        default: true
      }
    end.compact
  end

  def default_views
    DEFAULT_VISIBLE_FILTERS.map do |i|
      {
        id: i,
        name: I18n.t("itil.problem.list_views.#{i}"),
        default: true
      }
    end
  end
  module_function :default_views
end
