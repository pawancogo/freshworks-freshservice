# frozen_string_literal: true
module AuditLog
  module Transformers
    module ExportTransformer
      class RequesterExport < AuditLog::Transformers::ExportTransformer::BaseExport
        include ExportCsvUtil

        def name_to_translations_map(headers)
          headers.each_with_object({}) { |header, map| map[header[:value]] = header[:label] }
        end

        def source
          'requester'
        end

        def object_name(properties = {})
          MspI18nUtil.i18n('module_names.Requesters')
        end

        def translated_column_labels
          headers = export_customer_fields('contact')
          name_map = name_to_translations_map(headers)
          translated_column_labels = []

          changes[:columns].each do |column|
            if column[:is_default]
              column_name = column[:name]
              translated_column_labels << (name_map[column_name].presence || column[:label])
            else
              translated_column_labels << CustomTranslate.label(column[:label])
            end
          end

          translated_column_labels
        end

        def humanize_data_export_create_changes
          humanized_changes = super
          humanized_changes << humanized_filter_changes

          humanized_changes
        end

        def requested_module_name
          MspI18nUtil.i18n("module_names.requester")
        end

        def humanized_details_header
          Array.wrap(I18n.t("audit_log.data_export.description.requested_module_export", module_name: requested_module_name))
        end

        def humanized_filter_changes
          filters = changes[:filters]
          return if filters.blank?

          # translation_required
          Array.wrap("<strong>#{get_requester_filter_label}:</strong> #{get_requester_filter_type(filters.first[:all_contacts])}")
        end

        def get_requester_filter_label
          I18n.t("audit_log.data_export.description.filter_module_by", module_name: MspI18nUtil.i18n('module_names.requesters'))
        end

        def get_requester_filter_type(all_contacts)
          I18n.t(all_contacts ? 'user.all_users' : 'user.active_users', users: object_name)
        end
      end
    end
  end
end
