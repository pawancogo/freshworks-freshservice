# frozen_string_literal: true

module Ticket
  module PostIncidentReport
    module Constants
      # Maximum allowed file size for document validation (16 MB in bytes)
      MAX_LENGTH_TEXT = 16777216
      TEMPLATE_LIMIT = 25

      DEFAULT_TEMPLATE_NAME = 'Freshservice PIR template'
      ALLOWED_EXPORT_FORMAT = %w(pdf docx).freeze
      ALLOWED_TEMPLATE_EXPORT_FORMAT = %w(docx).freeze
      PRESIGNED_URL_EXPIRY = 10.minutes.to_i
      GENERATE_SUMMARY_EXPIRY = 15.minutes.to_i
      SUMMARY_FIELDS = ['Observed symptoms', 'Root cause', 'Impact', 'Diagnostic steps', 'Resolution steps', 'Prevention steps', 'Timeline entries', 'Action items'].freeze
      FREDDY_PIR_RETENTION_PERIOD = 72.to_i
      FREDDY_REPORT_STATE = { not_initiated: 1, in_progress: 2, completed: 3 }.freeze
      SAMPLE_TEMPLATE_PATH = 'data/pir_templates/default/freshservice_pir_template.docx'
      TEMPLATE_FIELD_MAPPINGS = { name: :title, template_data: :content_html, is_related_incident_enabled: :related_incident_enabled }.freeze
      PIR_FIELD_MAPPINGS = { is_related_incident_enabled: :related_incident_enabled }.freeze

      # RTS Event Constants
      PIR_RTS_CHANNEL_NAME = 'fs_tkt_pir_update_'.freeze
      PIR_RTS_EVENT_CONTEXT_TYPE = 'post_incident_report'.freeze
      PIR_RTS_EVENT_ACTIONS = {
        created: 'pir_created',
        updated: 'pir_updated',
        deleted: 'pir_deleted'
      }.freeze

      # Agent portal URL path template for PIR view
      AGENT_PORTAL_PIR_PATH_TEMPLATE = '/a/tickets/%{ticket_display_id}/post-incident-report'

      MAX_SHARER_NAMES_DISPLAY = 3

      extend self

      def permitted_fields
          %w(ticket_id content_html subject is_related_incident_enabled post_incident_report_template_id)
      end

      def permitted_update_params
        @@permitted_update_fields ||= %w(content_html subject state)
      end

      def permitted_export_params
        @@permitted_export_fields ||= %w(ticket_id type)
      end

      def permitted_template_export_params
        @@permitted_template_export_params ||= %w(workspace_id type)
      end

      def permitted_template_params
        @@permitted_template_params ||= permitted_template_update_params + [{ attachment: [:id, :channel_name, :ti] }]
      end

      def permitted_fetch_transformed_content_params
        @@permitted_fetch_transformed_content_params ||= %w(workspace_id token)
      end

      def permitted_template_update_params
        @@permitted_template_update_params ||= %w[name template_data state is_related_incident_enabled]
      end

      def permitted_generate_summary_params

          [:regenerate, :target_lang, { context: [:channel_name, :ti, :post_incident_report_template_id, :is_related_incident_enabled] }]
      end

      def required_features
        @@required_features ||= %i(major_incident).freeze
      end

      def post_incident_reports_path(account_id:, workspace_id:, ticket_id:)
        "#{workspace_path(account_id: account_id, workspace_id: workspace_id)}tickets/#{ticket_id}/"
      end

      def object_path(account_id:, workspace_id:, ticket_id:, id:)
        pir_path = post_incident_reports_path(account_id: account_id, workspace_id: workspace_id, ticket_id: ticket_id)
        "#{pir_path}pir/#{id}/msg.json"
      end

      def workspace_path(account_id:, workspace_id:)
        "#{account_prefix(account_id: account_id)}#{workspace_id}/"
      end

      def account_prefix(account_id:)
        "#{Digest::SHA256.hexdigest(account_id.to_s)}/"
      end

      def pir_export_path(account_id:, workspace_id:, ticket_id:, id:)
        pir_path = post_incident_reports_path(account_id: account_id, workspace_id: workspace_id, ticket_id: ticket_id)
        "tmp/#{pir_path}pir/#{id}/"
      end

      def post_incident_report_template_path(account_id:, template_id:, workspace_id:)
        "#{workspace_path(account_id: account_id, workspace_id: workspace_id)}pir_template/#{template_id}/"
      end

      def pir_template_export_path(account_id:, template_id:, workspace_id:)
        template_path = post_incident_report_template_path(account_id: account_id, template_id: template_id, workspace_id: workspace_id)
        "tmp/#{template_path}"
      end

      def default_template
        @@default_template ||= load_template
      end

      def load_template
        template_path = Rails.root.join('components/ticket/app/views/ticket/post_incident_reports/default_template.html')
        File.read(template_path)
      end
    end
  end
end
