# frozen_string_literal: true

module Ticket
  class PostIncidentReportFilter
    # Filter constants
    DEFAULT_FILTER = 'all'
    ALL_FILTER = 'all'
    SHARED_WITH_ME_FILTER = 'pirs_shared_with_me'

    # Sort constants
    DEFAULT_SORT = :created_at
    DEFAULT_SORT_ORDER = :desc

    # Allowed sort columns
    ALLOWED_SORT_COLUMNS = %w[created_at updated_at].freeze

    class << self
      def filter_list
        [
          {
            id: ALL_FILTER,
            name: I18n.t(:'post_incident_reports.support_portal.filters.all'),
            default: true
          },
          {
            id: SHARED_WITH_ME_FILTER,
            name: I18n.t(:'post_incident_reports.support_portal.filters.pirs_shared_with_me'),
            default: false
          }
        ]
      end

      def sort_list
        [
          {
            id: 'created_at',
            name: I18n.t(:'post_incident_reports.support_portal.sort.created_at')
          },
          {
            id: 'updated_at',
            name: I18n.t(:'post_incident_reports.support_portal.sort.updated_at')
          }
        ]
      end

      def sort_type_list
        [
          [I18n.t(:'post_incident_reports.support_portal.sort_order.asc'), 'asc'],
          [I18n.t(:'post_incident_reports.support_portal.sort_order.desc'), 'desc']
        ]
      end

      def agent_portal_pir_url(account, ticket_display_id)
        "#{account.full_url}#{Ticket::PostIncidentReport::Constants::AGENT_PORTAL_PIR_PATH_TEMPLATE % { ticket_display_id: ticket_display_id }}"
      end
    end

    # Module type enum value for PostIncidentReport in itil_sharers table
    # TODO: Replace with actual constant once enum is defined
    # Common values: 1=ticket, 2=Service Request, 3=change, 4=problem, 5=release, 6=post_incident_report
    PIR_MODULE_TYPE_ENUM_VALUE = 6
  end
end
