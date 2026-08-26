# frozen_string_literal: true
module Export::CustomReports::Constants::RolesConstants
  # used while roles migration #FS-54299
  ALL_REPORT_PERMISSIONS = REPORT_PRIVILEGES.keys.freeze

  REPORTS_MODULE_NAMES = %w[ticket itil_change cmdb].freeze

  # view and edit and delete report permission
  # view and edit report permission
  REPORT_PERMISSION_GROUPS = {
      ticket_view_edit_delete: [:view_ticket_custom_reports, :manage_ticket_custom_reports, :delete_ticket_custom_reports],
      itil_change_view_edit_delete: [:view_itil_change_custom_reports, :manage_itil_change_custom_reports, :delete_itil_change_custom_reports],
      cmdb_view_edit_delete: [:view_cmdb_custom_reports, :manage_cmdb_custom_reports, :delete_cmdb_custom_reports],
      ticket_view_edit: [:view_ticket_custom_reports, :manage_ticket_custom_reports],
      itil_change_view_edit: [:view_itil_change_custom_reports, :manage_itil_change_custom_reports],
      cmdb_view_edit: [:view_cmdb_custom_reports, :manage_cmdb_custom_reports]
  }.deep_freeze

  # analytics full access
  # analytics view only access
  ANALYTICS_PERMISSION_GROUPS = {
      ticket_full_access: [:analytics_view_tickets, :analytics_edit_tickets, :analytics_manage_tickets],
      itil_change_full_access: [:analytics_view_changes, :analytics_edit_changes, :analytics_manage_changes],
      cmdb_full_access: [:analytics_view_assets, :analytics_edit_assets, :analytics_manage_assets],
      ticket_view_access: [:analytics_view_tickets],
      itil_change_view_access: [:analytics_view_changes],
      cmdb_view_access: [:analytics_view_assets],
      timesheet_view_access: [:analytics_view_timesheets]
  }.deep_freeze
end
