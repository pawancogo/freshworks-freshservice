# frozen_string_literal: true
module Itil
  module AnalyticReports
    module Constants
      RAILS_ISO_LOCALE_MAPPINGS_ANALYTICS = {
        'ja-JP' => 'ja',
        'lv-LV' => 'lv',
        'nb-NO' => 'no',
        'ru-RU' => 'ru',
        'sv-SE' => 'sv',
        'cy-GB' => 'cy',
        'zh-CN' => 'zh'
      }.deep_freeze

      ACCOUNT_ACTIVATION_URL = "#{FRESHVISUALS_CONFIG['base_url']}/applications/tenants/%{account}/activate"

      ACCOUNT_DEACTIVATION_URL = "#{FRESHVISUALS_CONFIG['base_url']}/applications/tenants/%{account}/deactivate"

      ACCOUNT_DELETION_URL = "#{FRESHVISUALS_CONFIG['base_url']}/applications/tenants/%{account}"

      USER_UPDATE_URL = "#{FRESHVISUALS_CONFIG['base_url']}/applications/updateUser"

      USER_DELETION_URL = "#{FRESHVISUALS_CONFIG['base_url']}/applications/users"

      TRANSFER_OWNERSHIP_URL = "#{FRESHVISUALS_CONFIG['base_url']}/applications/reportgroups/transfer-ownership"

      REPORTS_COUNT_URL = "#{FRESHVISUALS_CONFIG['base_url']}/applications/reportgroups-by-user?includeTrash=true"

      SCHEDULE_EXPORT_URL = "#{FRESHVISUALS_CONFIG['base_url']}/app/export/%{uuid}"

      PRIVILEGE_VALUE_MAP = {0 => 'None', 1 => 'View', 3 => 'Edit', 7 => 'Manage'}.deep_freeze

      # Can be extended to include account level feature checks also
      CURATED_REPORTS_MAPPING_V1 = [
        {
          'report_name': 'Problems Overview',
          'user_level_privileges': [:analytics_view_problems]
        },
        {
          'report_name': 'Changes Overview',
          'user_level_privileges': [:analytics_view_changes]
        },
        {
          'report_name': 'Release Overview',
          'user_level_privileges': [:analytics_view_releases]
        },
        {
          'report_name': 'Inventory Overview',
          'user_level_privileges': [:analytics_view_assets]
        },
        {
          'report_name': 'Software Overview',
          'user_level_privileges': [:analytics_view_software]
        },
        {
          'report_name': 'Contracts Overview',
          'user_level_privileges': [:analytics_view_contracts]
        },
        {
          'report_name': 'Alert Management Overview',
          'user_level_privileges': [:analytics_view_alerts]
        },
        {
          'report_name': 'Orchestration Metrics',
          'user_level_privileges': [:analytics_view_orchestration]
        },
        {
          'report_name': 'Virtual Agent Overview',
          'user_level_privileges': [:analytics_view_virtual_agent]
        },
        {
          'report_name': 'Purchase Orders Overview',
          'user_level_privileges': [:analytics_view_purchase_orders]
        },
        {
          'report_name': 'On-call Management Overview',
          'user_level_privileges': [:analytics_view_oncall]
        },
        {
          'report_name': 'Ticket Backlog',
          'user_level_privileges': [:analytics_view_tickets]
        },
        {
          'report_name': 'SLA Violations Overview',
          'user_level_privileges': [:analytics_view_tickets]
        },
        {
          'report_name': 'Service Request Reports',
          'user_level_privileges': [:analytics_view_tickets]
        },
        {
          'report_name': 'Helpdesk Load Analysis',
          'user_level_privileges': [:analytics_view_tickets]
        },
        {
          'report_name': 'Helpdesk at a Glance',
          'user_level_privileges': [:analytics_view_tickets]
        },
        {
          'report_name': 'Agent Performance',
          'user_level_privileges': [:analytics_view_tickets]
        },
        {
          'report_name': 'Users Overview',
          'user_level_privileges': [:analytics_view_users]
        },
        {
          'report_name': 'Tasks Overview',
          'user_level_privileges': [:analytics_view_tasks]
        },
        {
          'report_name': 'Approvals Overview',
          'user_level_privileges': [:analytics_view_tickets, :analytics_view_changes]
        },
        {
          'report_name': 'Service Health Monitoring - Overview',
          'user_level_privileges': [:analytics_view_services]
        }
      ].deep_freeze

      CURATED_REPORTS_MAPPING_V2 = [
        {
          'report_name': 'Overview of Problems',
          'user_level_privileges': [:analytics_view_problems]
        },
        {
          'report_name': 'Overview of Changes',
          'user_level_privileges': [:analytics_view_changes]
        },
        {
          'report_name': 'Overview of Releases',
          'user_level_privileges': [:analytics_view_releases]
        },
        {
          'report_name': 'Overview of Inventory',
          'user_level_privileges': [:analytics_view_assets]
        },
        {
          'report_name': 'Overview of Cloud Assets',
          'user_level_privileges': [:analytics_view_assets]
        },
        {
          'report_name': 'Overview of Software',
          'user_level_privileges': [:analytics_view_software]
        },
        {
          'report_name': 'Overview of Contracts',
          'user_level_privileges': [:analytics_view_contracts]
        },
        {
          'report_name': 'Overview of Alerts',
          'user_level_privileges': [:analytics_view_alerts]
        },
        {
          'report_name': 'Overview of Orchestration Transactions',
          'user_level_privileges': [:analytics_view_orchestration]
        },
        {
          'report_name': 'Overview of Purchase Orders',
          'user_level_privileges': [:analytics_view_purchase_orders]
        },
        {
          'report_name': 'On-call Management Overview',
          'user_level_privileges': [:analytics_view_oncall]
        },
        {
          'report_name': 'Service Desk Overview',
          'user_level_privileges': [:analytics_view_tickets]
        },
        {
          'report_name': 'Employee Satisfaction',
          'user_level_privileges': [:analytics_view_tickets]
        },
        {
          'report_name': 'Agent  Performance',
          'user_level_privileges': [:analytics_view_tickets]
        },
        {
          'report_name': 'Ticket Lifecycle',
          'user_level_privileges': [:analytics_view_tickets]
        },
        {
          'report_name': 'Service Desk Trends',
          'user_level_privileges': [:analytics_view_tickets]
        },
        {
          'report_name': 'Service Health Monitoring - Overview',
          'user_level_privileges': [:analytics_view_services]
        },
        {
          'report_name': 'Freddy AI Agent Overview',
          'user_level_privileges': [:analytics_view_freddy_ai_agent]
        },
        {
          'report_name': 'Freddy AI Copilot Overview',
          'user_level_privileges': [:analytics_view_copilot]
        },
        {
          'report_name': 'Freddy AI Copilot Value Report',
          'user_level_privileges': [:analytics_view_copilot]
        },
        {
          'report_name': 'Conversational Insights Usage Report',
          'user_level_privileges': [:analytics_view_tickets]
        }
      ].deep_freeze

      MSP_CURATED_REPORTS_MAPPING_V2 = [
        {
          'report_name': 'Solution Articles: Effectiveness and Status',
          'user_level_privileges': [:analytics_view_kbase]
        },
        {
          'report_name': 'Active Users across Clients',
          'user_level_privileges': [:analytics_view_users]
        },
        {
          'report_name': 'Client Satisfaction Survey Insights',
          'user_level_privileges': [:analytics_view_tickets]
        },
        {
          'report_name': 'Agent Group Performance',
          'user_level_privileges': [:analytics_view_tickets]
        },
        {
          'report_name': 'Service Desk Essentials',
          'user_level_privileges': [:analytics_view_tickets]
        },
        {
          'report_name': 'Client-specific Summary of Ticket Resolution',
          'user_level_privileges': [:analytics_view_tickets]
        },
        {
          'report_name': 'Agent Performance',
          'user_level_privileges': [:analytics_view_tickets]
        },
        {
          'report_name': 'Service Performance for Clients',
          'user_level_privileges': [:analytics_view_tickets]
        },
        {
          'report_name': 'Overview of Time Entries',
          'user_level_privileges': [:analytics_view_timesheets]
        },
        {
          'report_name': 'Overview of Orchestration Transactions',
          'user_level_privileges': [:analytics_view_orchestration]
        }
      ].deep_freeze

      def curated_reports_mapping_v2
        WorkspaceStrategies::Helpers::Analytics.fetch('curated_reports_by_privilege')
      end
    end
  end
end
