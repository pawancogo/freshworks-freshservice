# frozen_string_literal: true
module AuditLog
  module Transformers
    module ExportTransformer
      class ExportRegistry < AuditLog::Transformers::Base
        SOURCE_VS_TRANSFORMER = {
         DataExport::EXPORT_TYPE[:ticket] => AuditLog::Transformers::ExportTransformer::TicketExport,
         DataExport::EXPORT_TYPE[:agent] => AuditLog::Transformers::ExportTransformer::AgentExport,
         DataExport::EXPORT_TYPE[:contact] => AuditLog::Transformers::ExportTransformer::RequesterExport,
         DataExport::EXPORT_TYPE[:ci] => AuditLog::Transformers::ExportTransformer::AssetExport,
         DataExport::EXPORT_TYPE[:application] => AuditLog::Transformers::ExportTransformer::ApplicationExport,
         DataExport::EXPORT_TYPE[:application_installation] => AuditLog::Transformers::ExportTransformer::ApplicationInstallationExport,
         DataExport::EXPORT_TYPE[:application_user] => AuditLog::Transformers::ExportTransformer::ApplicationUserExport,
         DataExport::EXPORT_TYPE[:asset_installation] => AuditLog::Transformers::ExportTransformer::AssetInstallationExport
        }

        def self.get_export_transformer_class(source)
          return SOURCE_VS_TRANSFORMER[source]
        end
      end
    end
  end
end
