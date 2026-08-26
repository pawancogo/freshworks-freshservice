# frozen_string_literal: true
module AuditLog
  module Transformers
    module ExportTransformer
      class AssetExport < AuditLog::Transformers::ExportTransformer::BaseExport
        include ExportCsvUtil

        VIEW_NAME_TO_TRANSLATION_KEY_MAPPER = {
          'all_assets' => 'cmdb.items.filters.default.all_assets',
          'assets_added_in_last_30_days' => 'cmdb.items.filters.default.last_30_days_assets',
          'assets_with_warranty_expiring_in_next_30_days' => 'cmdb.items.filters.default.expiring_in_30_days_assets',
          'assets_in_use' => 'cmdb.items.filters.default.in_use_assets',
          'all_cloud_assets' => 'cmdb.software.all_cloud_assets',
          'cloud_assets_added_in_last_30_days' => 'cmdb.items.filters.default.cloud_assets_added_in_last_30_days'
        }

        def name_to_translations_map(headers)
          map = {}

          headers.each do|header|
            map[header[:value]] = header[:label]
          end

          map
        end

        def source
          'ci'
        end

        def object_name(properties)
          I18n.t('cmdb.items.ci_export_assets')
        end

        def humanized_export_format
          changes[:format] = 'xls' if changes[:format] == 'xlsx'

          super
        end

        def translated_column_labels
          headers = Asset::FieldsWrapper.new.export_root_field_headers
          name_map = name_to_translations_map(headers)
          translated_column_labels = []

          changes[:columns].each do |column|
            if column[:is_default]
              if column[:type_field]
                type_field_name = column[:name]
                prefix = type_field_name.sub(/_\d+$/, '')
                translated_column_labels << I18n.t("ci_type_fields.default_#{prefix}")
              else
                # in cloud inventory export, workspace_id is the name for workspace field so handling explicitly to translate it
                column_name = ( (column[:name] == 'workspace_id') ? 'workspace_name' : column[:name] )
                translated_column_labels << (name_map[column_name] || column_name)
              end
            else
              translated_column_labels << CustomTranslate.label(column[:label])
            end
          end

          translated_column_labels
        end

        def humanized_view_name_changes
          is_additional_filters = changes[:filter_view][:is_additional_filter_applied]
          view_name_id = changes[:filter_view][:view_id]

          translated_view_name = (view_name_id.present? ? I18n.t(VIEW_NAME_TO_TRANSLATION_KEY_MAPPER[view_name_id]) : changes[:filter_view][:view_name])
          Array.wrap("<strong>#{I18n.t('audit_log.data_export.description.view_name')}:</strong> #{translated_view_name}#{is_additional_filters ? " #{I18n.t('audit_log.data_export.description.with_additional_filters')}" : ''}")
        end

        def humanize_data_export_create_changes
          humanized_changes = super

          humanized_changes << (changes[:asset_type].present? ? humanized_filter_changes : humanized_view_name_changes)

          humanized_changes
        end

        def humanized_filter_changes
          is_asset_type_with_child_asset_types = changes[:asset_type][:is_child_type_included]
          asset_name = changes[:asset_type][:name]
          if asset_name == 'all_assets'
            type_name = I18n.t('cmdb.software.all_ci_assets')
          elsif asset_name == 'all_cloud_assets'
            type_name = I18n.t('cmdb.software.all_cloud_assets')
          else
            type_name = changes[:asset_type][:name]
          end

          Array.wrap("<strong>#{I18n.t('audit_log.data_export.description.asset_type')}:</strong> #{type_name}#{is_asset_type_with_child_asset_types ? " #{I18n.t('audit_log.data_export.description.with_child_types')}" : ''}")
        end
      end
    end
  end
end
