# frozen_string_literal: true
module AuditLog
  module Transformers
    module ExportTransformer
      class TicketExport < AuditLog::Transformers::ExportTransformer::BaseExport
        include ExportCsvUtil

        def name_to_translations_map(headers)
          map = {}

          headers.each do|header|
            map[header[:value]] = header[:label]
          end

          map
        end

        def source
          'ticket'
        end

        def object_name(properties)
          I18n.t('ticket.ticket_export')
        end

        def translated_column_labels
          headers = Ticket::TicketModelExtension.csv_headers
          # can we use requestStore to store this map as this is a common map for all the tickets in a single account?
          name_map = name_to_translations_map(headers)
          translated_column_labels = []

          changes[:columns].each do |column|
            if column[:is_default]
              column_name = column[:name]
              translated_column_labels << name_map[column_name] if name_map[column_name].present?
            else
              translated_column_labels << CustomTranslate.label(column[:label])
            end
          end

          translated_column_labels
        end

        def humanized_view_name_changes
          is_additional_filters = changes[:filter_view][:is_additional_filters_applied]
          # translation_required
          Array.wrap("<strong>#{I18n.t('audit_log.data_export.description.view_name')}:</strong> #{changes[:filter_view][:name]}#{is_additional_filters ? " #{I18n.t('audit_log.data_export.description.with_additional_filters')}" : ''}")
        end

        def humanize_data_export_create_changes
          humanized_changes = super

          humanized_changes << humanized_filter_changes
          humanized_changes << humanized_view_name_changes

          humanized_changes
        end

        def humanized_filter_changes
          humanized_filter_changes = []
          filters = changes[:filters]
          return nil if filters.blank?

          filters.each do |filter|
            next if filter[:type] != TicketConstants::FILTER_TYPE.TIME_FILTER
            filter_label = get_filter_label(filter[:name])
            humanized_filter_changes << get_absolute_time_filter(filter[:absolute_time_filter], filter_label) if filter[:absolute_time_filter].present?
            humanized_filter_changes << get_relative_time_filter(filter[:relative_time_filter], filter_label) if filter[:relative_time_filter].present?
          end

          return nil if humanized_filter_changes.blank?

          # translation_required
          Array.wrap("<strong>#{I18n.t('audit_log.data_export.description.filter_tickets_by')}:</strong> #{humanized_filter_changes.join(', ')}")
        end

        def get_relative_time_filter(relative_filter, filter_label)
          # translation_required
          options = {
            filter_label: filter_label,
            filter_value: I18n.t("export_data.#{relative_filter}")
          }
          I18n.t("audit_log.data_export.description.filters.relative_filter", **options)
        end

        def get_absolute_time_filter(absolute_filter, filter_label)
          date_format_options = {include_year: true, format: :short_day}
          start_date = formated_date(absolute_filter[:start_date].to_date, date_format_options)
          end_date = formated_date(absolute_filter[:end_date].to_date, date_format_options)
          # translation_required
          options = {
            start_date: start_date,
            end_date: end_date,
            filter_label: filter_label
          }
          I18n.t("audit_log.data_export.description.filters.absolute_filter", **options)
        end

        def get_filter_label(filter_name)
          return I18n.t("export_data.created_time") if filter_name.eql?('created_at')
          I18n.t("export_data.#{filter_name}")
        end

        def translate(key, options = {})
          I18n.t("audit_log.jolt_common.description.#{key}", **options)
        end
      end
    end
  end
end
