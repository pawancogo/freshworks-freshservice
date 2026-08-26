# frozen_string_literal: true

module Ticket
  module PostIncidentReport
    module TableViewConstants
      TABLE_VIEW = :table
      COMPACT_VIEW = :compact
      VIEW_PREFERENCES = [TABLE_VIEW, COMPACT_VIEW]
      FILTER_TYPE = { default_post_incident_report_filter: 13 }

      DEFAULT_INDEX_FIELDS = %i(filter query_hash only)
      DEFAULT_PIR_INDEX_FIELDS_PUBLIC = %i(filter query) # can be merged with DEFAULT_INDEX_FIELDS when subject param is enabled for PIR private API

      ORDER_TYPE = %w(asc desc).freeze

      HEADER_COLUMNS = %w(subject ticket_id updated_by state created_at workspace_id display_id impacted_services approval_status)

      TABLE_UI_COLUMNS = [
        {name: :display_id, key: :human_display_id, label: 'PIR Display Id', position: 1, selected: true, column: 'display_id', fixed: true},
        {name: :subject, key: :subject, label: 'js_translations.post_incident_reports.subject', position: 2, selected: true, column: 'subject', fixed: true},
        {name: :ticket_id, key: :subject, label: 'js_translations.post_incident_reports.ticket_id', position: 3, selected: true, column: 'ticket_id', fixed: true},
        {name: :state, key: :state, label: 'js_translations.post_incident_reports.state', position: 4, selected: true, column: 'state', fixed: true},
        {name: :approval_status, key: :approval_status, label: 'js_translations.post_incident_reports.approval_status', position: 5, selected: true, column: 'approval_status', fixed: true},
        {name: :updated_by, key: :updated_by, label: 'js_translations.post_incident_reports.created_by', position: 6, selected: true, column: 'updated_by', sideload: true, association: :requester_only_fetch_name},
        {name: :impacted_services, key: :impacted_services, label: 'js_translations.post_incident_reports.impacted_services', position: 7, selected: true, column: 'ticket.impacted_services', sideload: true},
        {name: :created_at, key: :created_at, label: 'js_translations.post_incident_reports.created_at_date', position: 8, selected: false, column: 'created_at'}
      ].freeze

      WORKSPACE_UI_COLUMNS = [
        {name: :workspace_id, key: :workspace_id, label: 'js_translations.common.workspace', selected: true, position: 0, association: :workspace, column: 'workspace_id'}
      ].freeze
    end
  end
end
