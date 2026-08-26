# frozen_string_literal: true
module AuditLog
  module Transformers
    module ExportTransformer
      class ApplicationInstallationExport < AuditLog::Transformers::ExportTransformer::BaseExport
        include ExportCsvUtil

        def name_to_translations_map(headers)
          map = {}

          headers.each do |header|
            map[header[:value]] = header[:label]
          end

          map
        end

        def source
          'application_installation'
        end

        def object_name(properties)
          I18n.t('cmdb.items.application_installation_export')
        end

        def translated_column_labels
          headers = Software::SoftwareExportUtils.application_installation_csv_headers
          name_map = name_to_translations_map(headers)
          translated_column_labels = []

          changes[:columns].each do |column|
            column_name = column[:name]
            translated_column_labels << (name_map[column_name] || column_name)
          end

          translated_column_labels
        end

        def humanized_software_name
          Array.wrap("<strong>#{I18n.t('audit_log.data_export.description.software_name')}:</strong> #{changes[:software][:name]}")
        end

        def humanize_data_export_create_changes
          humanized_changes = super

          humanized_changes.insert(2, humanized_software_name)

          humanized_changes
        end
      end
    end
  end
end
