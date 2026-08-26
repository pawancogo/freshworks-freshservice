# frozen_string_literal: true

module Asset
  module AssetDataExport
    class AssetExportOptionsBuilder < Export::Options::ExportOptionsBuilder
      include Cmdb::Export::ExportOptionsHelper

      ASSET_EXPORT_PARAMS_EXPECTED_KEYS = %i[
        data_hash
        format
        export_mode
        ci_type_id
        subtree
        filter_view_metadata
        export_fields
      ].freeze

      AssetExportParamsStruct = Struct.new(*ASSET_EXPORT_PARAMS_EXPECTED_KEYS, keyword_init: true)

      attr_reader :asset_export_params, :workspace_id, :is_asset_inventory_export

      def initialize(asset_export_params)
        super(asset_export_params)
        @is_asset_inventory_export = asset_export_params.key?(:asset_inventory_export)
        @asset_export_params = AssetExportParamsStruct.new(asset_export_params.slice(*ASSET_EXPORT_PARAMS_EXPECTED_KEYS))
        @workspace_id = extract_workspace_id_from_data_hash
      end

      private

      def extract_workspace_id_from_data_hash
        return Workspace::PRIMARY_WORKSPACE_DISPLAY_ID if Workspace.single_workspace_mode
        return Workspace::GLOBAL_WORKSPACE_DISPLAY_ID if asset_export_params.data_hash.nil? || asset_type_export_mode?
        # asset_export_params.data_hash will in array format for cloud inventory export
        filter_data_hash = asset_export_params.data_hash.kind_of?(Array) ? asset_export_params.data_hash : ActiveSupport::JSON.decode(asset_export_params.data_hash)
        workspace_filter = filter_data_hash.detect { |filter| filter['condition'] == 'workspace_id' } if asset_export_params.data_hash.present?
        workspace_filter.present? ? workspace_filter['value'].to_i : Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      end

      def build_columns
        columns = []
        return columns unless asset_export_params.export_fields
        custom_level_fields = extract_custom_level_fields
        asset_export_params.export_fields.except('levelfields').keys.each do |default_root_field|
          columns << { is_default: true, name: default_root_field }
        end
        asset_export_params.export_fields['levelfields'].each do |level_field_name, level_field_label|
          column_hsh = ( custom_level_fields.include?(level_field_name) ? { is_default: false, label: level_field_label, type_field: true } : { is_default: true, name: level_field_name, type_field: true } )
          columns << column_hsh
        end
        columns
      end

      def get_format
        asset_export_params.format
      end

      def extract_custom_level_fields
        return [] if asset_export_params.export_fields['levelfields'].blank?
        level_fields = asset_export_params.export_fields['levelfields'].keys
        default_level_fields = Cmdb::CiTypeField.where("name IN (?) AND field_type LIKE 'default_%'", level_fields).pluck(:name)
        level_fields - default_level_fields
      end

      def build_additional_options
        additional_options = {}
        additional_options[:filter_view] = build_filter_view
        additional_options[:asset_type] = build_asset_type
        additional_options[:columns_workspace] = build_columns_workspace(workspace_id)
        additional_options[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
        additional_options
      end

      def build_filter_view
        current_view_export_mode? ? JSON.parse(asset_export_params.filter_view_metadata) : {}
      end

      def build_asset_type
        return {} unless asset_type_export_mode?
        ci_type = Cmdb::CiType.find_from_cache(id: asset_export_params.ci_type_id.to_i) if asset_export_params.ci_type_id.present?
        ci_type = nil if cloud_inventory_export? && ci_type.id == Account.current.ci_types.cloud.id # When "All Cloud Assets" is selected in asset type export mode
        {
          id: ci_type&.id,
          name: ci_type&.label || default_asset_type_name,
          is_child_type_included: child_type_included?
        }
      end

      def cloud_inventory_export?
        !is_asset_inventory_export
      end

      def default_asset_type_name
        is_asset_inventory_export ? 'all_assets' : 'all_cloud_assets'
      end

      def child_type_included?
        if asset_export_params.subtree.boolean? # asset_export_params.subtree will return boolean value for cloud inventory export
          asset_export_params.subtree
        else
          (asset_export_params.subtree == '1') ? true : false
        end
      end

      def current_view_export_mode?
        asset_export_params.export_mode == 'current_view'
      end

      def asset_type_export_mode?
        !current_view_export_mode?
      end
    end
  end
end
