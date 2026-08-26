# frozen_string_literal: true
module Software
  module SoftwareDataExport
    class AssetInstallationExportOptionsService < Export::Options::ExportOptionsService
      def self.source_key
        DataExport::EXPORT_TYPE[:asset_installation]
      end

      register_service

      def self.build_options(export_params)
        export_options = {}
        begin
          asset_installation_export_options_builder = Software::SoftwareDataExport::AssetInstallationExportOptionsBuilder.new(export_params)
          export_options = asset_installation_export_options_builder.build_export_options
         rescue => e
           Rails.logger.error("Exception on building options for asset installation export for account_id: #{Account.current.id} - #{e} : #{e.backtrace[0..5].join("\n")}")
        end
        export_options
      end

      def self.audit_enabled?
        true
      end

      def push_to_central_v2?
        true
      end

      def additional_keys
        [:filter_view, :columns_workspace, :workspace_id, :asset]
      end
    end
  end
end
