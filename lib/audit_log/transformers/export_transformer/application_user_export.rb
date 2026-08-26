# frozen_string_literal: true
module AuditLog
  module Transformers
    module ExportTransformer
      class ApplicationUserExport < AuditLog::Transformers::ExportTransformer::BaseExport
        include ExportCsvUtil

        def name_to_translations_map(headers)
          map = {}

          headers.each do |header|
            map[header[:value]] = header[:label]
          end

          map
        end

        def source
          'application_user'
        end

        def object_name(properties)
          I18n.t('cmdb.items.application_user_export')
        end

        def get_user_additional_fields_headers
          application_lookup_name = ::Account.current.cmdb_applications.find_by(id: changes[:software][:id])&.lookup_name
          return [] if application_lookup_name.blank?
          if application_lookup_name.eql?('microsoft 365')
            user_additional_fields_headers = Software::SoftwareExportUtils.microsoft_365_application_user_csv_headers
          else
            user_additional_fields_headers = Software::SoftwareExportUtils.application_user_additional_fields_csv_headers(application_lookup_name)
          end

          user_additional_fields_headers
        end

        def translated_column_labels
          headers = Software::SoftwareExportUtils.application_user_csv_headers + get_user_additional_fields_headers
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

        def humanized_view_name_changes
          Array.wrap("<strong>#{I18n.t('audit_log.data_export.description.view_name')}:</strong> #{I18n.t('solutions.visibility.all_users')}")
        end

        def humanize_data_export_create_changes
          humanized_changes = super

          humanized_changes << humanized_view_name_changes
          humanized_changes.insert(2, humanized_software_name)

          humanized_changes
        end
      end
    end
  end
end
