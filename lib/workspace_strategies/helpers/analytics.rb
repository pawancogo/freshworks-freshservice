# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module Analytics
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self

      private

      def allowed_keys
        @allowed_keys ||= %i[client_name client_secret curated_reports_by_privilege curated_restrictions? workspace_field_label report_modules].freeze
      end

      def msp_client_name
        FRESHVISUALS_CONFIG['msp_client_name']
      end

      def itsm_client_name
        FRESHVISUALS_CONFIG['client_name']
      end

      def msp_client_secret
        FRESHVISUALS_CONFIG['msp_client_secret']
      end

      def itsm_client_secret
        # Move the ITSM client ID to FWSS and rename the key as secret
        FRESHVISUALS_CONFIG['client_id']
      end

      def msp_curated_reports_by_privilege
        Itil::AnalyticReports::Constants::MSP_CURATED_REPORTS_MAPPING_V2
      end

      def itsm_curated_reports_by_privilege
        Itil::AnalyticReports::Constants::CURATED_REPORTS_MAPPING_V2
      end

      # TODO: This can be cleaned up once we introduce advance plan for MSP
      # Refer the revamp code here https://confluence.freshworks.com/pages/viewpage.action?pageId=549628438
      def itsm_curated_restrictions?
        true
      end

      def msp_curated_restrictions?
        false
      end

      def itsm_workspace_field_label
        'Workspace'
      end

      def msp_workspace_field_label
        'Client Name'
      end

      def itsm_report_modules
        @itsm_report_modules ||= ['Tickets', 'Problems', 'Changes', 'Releases', 'Assets', 'Tasks', 'Users', 'Groups', 'Departments', 'Timesheet', 'Alerts', 'Orchestration Transactions', 'Virtual Agent', 'Contracts', 'Purchase Orders', 'Software', 'On-call Schedules', 'Onboarding Requests', 'Offboarding Requests', 'Solutions', 'Services', 'Freddy Copilot Usage', 'Survey Question', 'Freddy AI Agent', 'workspace', 'Timeoff Requests', 'eSignature Usage', 'Journey Requests', 'Journey Request Activities'].reverse.freeze
      end

      def msp_report_modules
        @msp_report_modules ||= ['Tickets', 'Problems', 'Changes', 'Releases', 'Assets', 'Tasks', 'Users', 'Groups', 'Departments', 'Timesheet', 'Alerts', 'Orchestration Transactions', 'Virtual Agent', 'Contracts', 'Purchase Orders', 'Software', 'On-call Schedules', 'Onboarding Requests', 'Offboarding Requests', 'Solutions', 'Services', 'Freddy Copilot Usage', 'Survey Question', 'Freddy AI Agent', 'Client', 'Timeoff Requests', 'eSignature Usage'].reverse.freeze
      end
    end
  end
end
