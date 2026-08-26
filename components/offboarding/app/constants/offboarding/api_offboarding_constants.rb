# frozen_string_literal: true
module Offboarding
  module ApiOffboardingConstants
    TABLE_VIEW = :table
    COMPACT_VIEW = :compact
    VIEW_PREFERENCES = [TABLE_VIEW, COMPACT_VIEW]
    FILTER_TYPE = { default_offboarding_request_filter: 12 }
    INDEX_FILTER_FIELDS = %w(filter_name requester_id email updated_since).freeze

    ORDER_TYPE = %w(asc desc).freeze

    INDEX_FIELDS = %w(filter_name requester_id email order_by order_type updated_since include query_hash only cache filter).freeze

    SIDE_LOADING_PRIVATE_API = %w(requester status)

    TABLE_UI_COLUMNS = [
      {name: :subject, key: :subject, label: 'js_translations.employee_offboarding.request_fields.offboarding_request', position: 1, selected: true, column: 'subject', fixed: true},
      {name: :display_id, key: :display_id, label: 'js_translations.employee_offboarding.request_fields.offboarding_request', position: 1, selected: true, column: 'display_id', sideload: true, fixed: true},
      {name: :initiator, key: 'initiator.name', label: 'js_translations.employee_offboarding.request_fields.initiator', position: 2, selected: true, column: 'requester_id', association: :requester_only_fetch_name, fixed: true},
      {name: :created_at, key: :created_at, label: 'js_translations.employee_offboarding.request_fields.created_on', position: 3, selected: true, column: 'created_at'},
      {name: :status, key: 'status_name', label: 'js_translations.employee_offboarding.request_fields.request_status', position: 4, selected: true, column: 'status'},
      {name: :child_ticket_progress, key: :child_tickets, label: 'js_translations.employee_offboarding.request_fields.child_ticket_progress', position: 5, selected: true, column: 'child_ticket_progress'}
    ].freeze

    OFFBOARDING_COLUMNS_LIMIT = 20

    DEFAULT_COLUMNS = [
      [ :status, 'status', :dropdown],
      [ :created_at, 'created_at', :created_at],
      [ :requester_id, 'initiator', :requester],
      [ :ticket_id, 'ticket_id', :numeric_delimited]
    ]

    DEFAULT_COLUMNS_OPTIONS = Hash[DEFAULT_COLUMNS.map { |i| [i[0], i[1]] }]
    DEFAULT_COLUMNS_BY_KEY = Hash[DEFAULT_COLUMNS.map { |i| [i[2], i[1]] }]
    DEFAULT_COLUMNS_KEYS_BY_TOKEN = Hash[DEFAULT_COLUMNS.map { |i| [i[0], i[2]] }]

    def default_selected_columns
      @@default_selected_columns ||= {
        display_id: 'display_id',
        subject: 'subject',
        initiator: 'requester_id',
        created_at: 'created_at',
        status: 'status',
        child_ticket_progress: 'child_ticket_progress'
      }
    end
    module_function :default_selected_columns

    def default_column_names
      @@default_column_names ||= {
        display_id: 'display_id',
        subject: 'subject',
        initiator: 'requester_id',
        created_at: 'created_at',
        status: 'status',
        child_ticket_progress: 'child_ticket_progress'
      }
    end
    module_function :default_column_names

    def table_ui_columns
      @table_ui_columns ||= [
        {name: :subject, key: :subject, label: 'js_translations.employee_offboarding.request_fields.offboarding_request', position: 1, selected: true, column: 'subject', fixed: true},
        {name: :display_id, key: :display_id, label: 'js_translations.employee_offboarding.request_fields.offboarding_request', position: 1, selected: true, column: 'display_id', sideload: true, fixed: true},
        {name: :initiator, key: 'initiator.name', label: 'js_translations.employee_offboarding.request_fields.initiator', position: 2, selected: true, column: 'requester_id', association: :requester_only_fetch_name, fixed: true},
        {name: :created_at, key: :created_at, label: 'js_translations.employee_offboarding.request_fields.created_on', position: 3, selected: true, column: 'created_at'},
        {name: :status, key: 'status_name', label: 'js_translations.employee_offboarding.request_fields.request_status', position: 4, selected: true, column: 'status'},
        {name: :child_ticket_progress, key: :child_tickets, label: 'js_translations.employee_offboarding.request_fields.child_ticket_progress', position: 5, selected: true, column: 'child_ticket_progress'}
      ]
    end
    module_function :table_ui_columns
  end
end
