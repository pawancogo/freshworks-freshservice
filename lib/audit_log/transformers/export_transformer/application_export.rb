# frozen_string_literal: true
module AuditLog
  module Transformers
    module ExportTransformer
      class ApplicationExport < AuditLog::Transformers::ExportTransformer::BaseExport
        include ExportCsvUtil

        def name_to_translations_map(headers)
          map = {}

          headers.each do |header|
            map[header[:value]] = header[:label]
          end

          map
        end

        def source
          'application'
        end

        def object_name(properties)
          I18n.t('cmdb.items.application_export')
        end

        def translated_column_labels
          headers = Software::SoftwareExportUtils.application_csv_headers
          name_map = name_to_translations_map(headers)
          translated_column_labels = []

          changes[:columns].each do |column|
            if column[:is_default]
              column_name = column[:name]
              translated_column_labels << (name_map[column_name] || column_name)
            else
              translated_column_labels << CustomTranslate.label(column[:label])
            end
          end

          translated_column_labels
        end

        def humanized_details_header
          additional_filters = (changes[:filter_view].present? ? changes[:filter_view][:is_additional_filter_applied] : nil)

          Array.wrap("#{I18n.t("audit_log.data_export.description.requested_#{source}_export")}#{additional_filters ? " #{I18n.t('audit_log.data_export.description.with_filters_applied')}" : ''}")
        end
      end
    end
  end
end
