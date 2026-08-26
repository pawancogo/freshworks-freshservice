# frozen_string_literal: true
module ApiWorkspaceConstants
  # ControllerConstants
  WORKSPACE_COLUMNS_LIMIT = 20
  FILTER_TYPE = {default_workspace_filter: 14 }
  SORT_ORDER_FIELDS = [
    [ :asc     , 'asc'   ],
    [ :desc    , 'desc'  ]
  ]

  DEFAULT_MSP_WORKSPACE_ID = 3
  SORTABLE_CUSTOM_FIELDS_TYPES = [:custom_dropdown, :custom_checkbox, :custom_decimal, :custom_number, :custom_date]
  TABLE_VIEW = :table
  COMPACT_VIEW = :compact
  VIEW_PREFERENCES = [TABLE_VIEW, COMPACT_VIEW]
  ORDER_TYPE = SORT_ORDER_FIELDS.map(&:first).map(&:to_s).freeze

  def table_ui_columns
    [
      {name: :id, key: :id, label: I18n.t('client_header_fields.id'), position: 1, selected: true, column: 'display_id', fixed: true, default: true, is_sortable: true, sort_key: :id},
      {name: :name, key: :name, label: I18n.t('client_header_fields.name'), position: 2, selected: true, column: 'name', fixed: true, default: true, is_sortable: true, sort_key: :name},
      {name: :state, key: :state, label: I18n.t('client_header_fields.state'), position: 3, selected: true, column: 'state', default: true, is_sortable: true},
      {name: :updated_at_date, key: :updated_at, label: I18n.t('client_header_fields.updated_at'), selected: true, position: 4, column: 'updated_at', default: true, is_sortable: true, sort_key: :updated_at},
      {name: :primary_contact, key: 'primary_contact', label: I18n.t('client_header_fields.primary_contact'), position: 5, selected: true, column: 'primary_contact', default: true, is_sortable: true, sort_key: :primary_contact},
      {name: :portal_name, key: 'portal_name', label: I18n.t('export_data.workspace.mapped_support_portal_name'), position: 6, selected: true, column: 'portal_name', default: true, is_sortable: false},
      {name: :portal_url, key: 'portal_url', label: I18n.t('export_data.workspace.mapped_support_portal_url'), position: 7, selected: true, column: 'portal_url', default: true, is_sortable: false},
      {name: :email_domains, key: 'email_domains', label: I18n.t('export_data.workspace.email_domains'), position: 8, selected: true, column: 'email_domains', default: true, is_sortable: false},
      {name: :created_at_date, key: :created_at, label: I18n.t('client_header_fields.created_at'), selected: false, position: 9, column: 'created_at', default: true, is_sortable: true, sort_key: :created_at}
    ]
  end
  module_function :table_ui_columns

  def default_column_names
    {
      id: 'id',
      name: 'name',
      state: 'due_by',
      status: 'status',
      created_at_date: 'created_at',
      updated_at_date: 'updated_at',
      created_by: 'created_by',
      primary_contact: 'primary_contact',
      portal_name: 'portal_name',
      portal_url: 'portal_url',
      email_domains: 'email_domains'
    }
  end
  module_function :default_column_names
end
