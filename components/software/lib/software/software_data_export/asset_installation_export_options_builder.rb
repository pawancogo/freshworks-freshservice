# frozen_string_literal: true
module Software
  module SoftwareDataExport
    class AssetInstallationExportOptionsBuilder < Export::Options::ExportOptionsBuilder
      include Cmdb::Export::ExportOptionsHelper

      attr_reader :workspace_id, :asset, :export_columns

      def initialize(asset_installtion_export_params)
        super(asset_installtion_export_params)
        @account = Account.current
        asset_display_id = asset_installtion_export_params[:asset_id].to_i
        @asset = @account.config_items.find_by(display_id: asset_display_id)
        @export_columns = asset_installtion_export_params[:export_columns]
        @workspace_id = Workspace.single_workspace_mode ? Workspace::PRIMARY_WORKSPACE_DISPLAY_ID : asset&.workspace_id
      end

      private

      def build_columns
        columns = []
        export_columns[:default_fields].each do |column|
          columns << { is_default: true, name: column[:value] }
        end
        columns
      end

      def build_additional_options
        additional_options = {}
        additional_options[:filter_view] = { }
        additional_options[:columns_workspace] = build_columns_workspace(workspace_id)
        additional_options[:asset] = build_asset_detail
        additional_options[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
        additional_options
      end

      def build_asset_detail
        {
          id: asset&.display_id,
          name: asset&.name
        }
      end
    end
  end
end
