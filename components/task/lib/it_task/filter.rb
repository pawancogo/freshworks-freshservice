# frozen_string_literal: true

module ItTask::Filter
  SORT_FIELDS = [
    [ :created_at,         'date_created'  ],
    [ :updated_at,         'last_modified' ],
    [ :due_date,           'due_date']
  ]

  SORT_SQL_BY_KEY = Hash[SORT_FIELDS.map { |i| [i[0], i[0]] }]

  def self.sort_field_options
    SORT_FIELDS.map { |i| [I18n.t("tickets_filter.sort_fields.#{i[1]}"), i[0]] }
  end

  SORT_ORDER_FIELDS = [
    [ :asc,  'asc'   ],
    [ :desc, 'desc'  ]
  ]
  SORT_ORDER_FIELDS_BY_KEY  = Hash[SORT_ORDER_FIELDS.map { |i| [i[0], i[0]] }]

  def self.sort_order_field_options
    SORT_ORDER_FIELDS.map { |i| [I18n.t("tickets_filter.sort_fields.#{i[1]}"), i[0]] }
  end
end
