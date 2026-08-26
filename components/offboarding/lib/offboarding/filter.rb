# frozen_string_literal: true
module Offboarding
  module Filter
    DEFAULT_FILTER = "my_open"

    DEFAULT_SORT = 'created_at'
    DEFAULT_SORT_ORDER = 'desc'

    SORT_FIELDS = [
      [ :created_at , "created_at" ],
      [ :status     , "status" ],
      [ :initiator , "initiator" ]
    ]

    SORT_SQL_BY_KEY    = Hash[SORT_FIELDS.map { |i| [i[0], i[0]] }]

    def self.sort_field_options
      SORT_FIELDS.map { |i| [I18n.t("offboarding_request_filter.sort_fields.#{i[1]}"), i[0]] }
    end

    SORT_ORDER_FIELDS = [
      [ :asc     , "asc"   ],
      [ :desc    , "desc"  ]
    ]
    SORT_ORDER_FIELDS_BY_KEY  = Hash[SORT_ORDER_FIELDS.map { |i| [i[0], i[0]] }]

    DEFAULT_VISIBLE_OFFBOARDING_FILTERS = %w( all my_open all_open my_completed).freeze
    DEFAULT_MY_VISIBLE_OFFBOARDING_FILTERS = %w( my_open my_completed).freeze

    # My Dashboard adds these filters in the seed dashboard though it is not visible in widget configuration.
    MY_DASHBOARD_HIDDEN_FILTERS = %w(all)

    def self.sort_order_field_options
      SORT_ORDER_FIELDS.map { |i| [I18n.t("offboarding_request_filter.sort_fields.#{i[1]}"), i[0]] }
    end

    def self.default_visible_filters
      (any_workspace_privilege?(:view_all_offboarding_requests) || User.current.privilege?(:admin_tasks)) ? DEFAULT_VISIBLE_OFFBOARDING_FILTERS : DEFAULT_MY_VISIBLE_OFFBOARDING_FILTERS
    end

    def self.any_workspace_privilege?(privilege)
      User.current&.user_workspaces(privilege).present?
    end

    def self.default_views
      default_visible_filters.map do |i| {
          id: i,
          name: I18n.t("js_translations.employee_offboarding.filter_views.#{i}"),
          default: true
        }
      end
    end
  end
end
