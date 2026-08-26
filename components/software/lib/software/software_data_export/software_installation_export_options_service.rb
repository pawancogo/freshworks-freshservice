# frozen_string_literal: true

module Software
  module SoftwareDataExport
    class SoftwareInstallationExportOptionsService < Export::Options::ExportOptionsService
      def self.source_key
        DataExport::EXPORT_TYPE[:application_installation]
      end

      register_service

      def self.build_options(export_params)
        export_options = {}
        begin
          export_params[:active_filter_id] ||= 'all_users'
          export_params[:active_filter_name] ||= 'All Users'
          export_params[:is_additional_filter_applied] ||= false

          builder = Software::SoftwareDataExport::SoftwareInstallationExportOptionsBuilder.new(export_params)
          export_options = builder.build_export_options
        rescue StandardError => e
          Rails.logger.error("Error building export options: #{e.message}")
        end
        export_options
      end

      # Return true on flag cleanup as base class returns false if we remove function
      def self.audit_enabled?
        true
      end

      def push_to_central_v2?
        true
      end

      def additional_keys
        [:filter_view, :columns_workspace, :workspace_id, :software]
      end
    end
  end
end
