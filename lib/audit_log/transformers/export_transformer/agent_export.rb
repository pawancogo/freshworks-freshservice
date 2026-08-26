# frozen_string_literal: true
module AuditLog
  module Transformers
    module ExportTransformer
      class AgentExport < AuditLog::Transformers::ExportTransformer::BaseExport
        include ExportCsvUtil
        include AgentsHelper
        include Gamification::GamificationUtil

        def name_to_translations_map(headers)
          headers.each_with_object({}) { |header, map| map[header[:name]] = header[:label] }
        end

        def source
          'agent'
        end

        def object_name(properties = {})
          I18n.t('module_names.Agents')
        end

        def translated_column_labels
          headers = construct_csv_headers_for_audit_log(changes[:columns].map { |column| column[:name] })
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
          I18n.t("module_names.agent")
        end

        def humanized_details_header
          Array.wrap(I18n.t("audit_log.data_export.description.requested_module_export", module_name: requested_module_name))
        end

        def humanized_filter_changes
          filters = changes[:filters]
          return if filters.blank?

          # translation_required
          Array.wrap("<strong>#{get_agent_filter_label}:</strong> #{get_agent_filter_type(filters.first[:all_agents])}")
        end

        def get_agent_filter_label
          I18n.t("audit_log.data_export.description.filter_module_by",  module_name: I18n.t('module_names.agents'))
        end

        def get_agent_filter_type(all_agents)
          I18n.t(all_agents ? 'user.all_users' : 'user.active_users' , users: object_name)
        end

        def current_account
          ::Account.current
        end

        def current_user
          ::User.current
        end
      end
    end
  end
end
