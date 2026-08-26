# frozen_string_literal: true
module Software
  module SoftwareDataExport
    class SoftwareUserExportOptionsService < Export::Options::ExportOptionsService
      def self.source_key
        DataExport::EXPORT_TYPE[:application_user]
      end

      register_service

      def self.build_options(export_params)
        export_options = {}
        begin
          software_user_export_options_builder = Software::SoftwareDataExport::SoftwareUserExportOptionsBuilder.new(export_params)
          export_options = software_user_export_options_builder.build_export_options
         rescue => e
           Rails.logger.error("Exception on building options for software user export for account_id: #{Account.current.id} - #{e} : #{e.backtrace[0..5].join("\n")}")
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
