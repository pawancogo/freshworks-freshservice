# frozen_string_literal: true

module AuditLog
  module Transformers
    module ExportTransformer
      class BaseExport < AuditLog::Transformers::Base
        attr_accessor :changes

        def initialize(entry, options = {})
          super(entry, options)
          @changes = entry[:content][:changes] || {}
        end

        def transform_description
          data_export
        end

        def object_linkable?
          false
        end

        def translated_column_labels
          []
        end

        def humanized_details_header
          # translation_required
          Array.wrap(I18n.t("audit_log.data_export.description.requested_#{source}_export"))
        end

        def humanized_export_format
          # translation_required
          Array.wrap("<strong>#{I18n.t('audit_log.data_export.description.exported_format')}:</strong> #{I18n.t("export_data.#{changes[:format]}")}")
        end

        def column_changes_needed?
          true
        end

        def humanized_column_changes
          return nil if translated_column_labels.blank?
          # translation_required
          Array.wrap("<strong>#{I18n.t('audit_log.data_export.description.exported_columns')}:</strong> #{translated_column_labels.join(', ')}")
        end

        def humanized_column_workspace_changes
          columns_workspace = changes[:columns_workspace]
          Array.wrap("<strong>#{I18n.t('audit_log.data_export.description.workspace')}:</strong> #{get_columns_workspace_name(columns_workspace)}") if columns_workspace.present?
        end

        def get_columns_workspace_name(columns_workspace)
          return I18n.t('audit_log.workspace.global_workspace') if columns_workspace[:display_id].eql?(::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
          columns_workspace[:name]
        end

        def data_export
          action = @action.to_sym
          humanize_data_export_create_changes if action == TransformerConstants::ACTION_CREATE
        end

        def humanize_data_export_create_changes
          humanized_changes = []

          humanized_changes << humanized_details_header
          humanized_changes << humanized_column_workspace_changes
          humanized_changes << humanized_export_format
          humanized_changes << humanized_column_changes

          humanized_changes.compact
        end
      end
    end
  end
end
