# frozen_string_literal: true
module Cmdb
  module DataExport
    module ExportOptionsServiceHelper
      def asset_export_options(args)
        {
      "columns": args[:columns],
      "filters": [],
      "format": "csv",
      "filter_view": ( args[:filter_view] ? filter_view_builder(args[:filter_view]) : {}),
      "asset_type": ( args[:asset_type] ? asset_type_builder(args[:asset_type]) : {}),
      "columns_workspace": args[:columns_workspace_hash],
      "workspace_id": Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
      "client_ip": "127.0.0.1"
  }
      end

      def filter_view_builder(args)
        {
          "view_id" => args['view_id'],
          "view_name" => args['view_name'],
          "is_additional_filter_applied" => args['is_additional_filter_applied'] || false
        }
      end

      def asset_type_builder(args)
        {
          id: args[:id],
          name: args[:name],
          is_child_type_included: args[:is_child_type_included]
        }
      end

      def columns_workspace_hash(workspace_id)
        {
          display_id: workspace_id,
          name: @account.workspaces.find_by(display_id: workspace_id)&.name
        }
          end

      def asset_export_columns_builder(default_fields, level_fields)
        columns_arr = []
        default_fields.each do |df_name|
          columns_arr << { is_default: true, name: df_name}
        end
        level_fields.each do |lf|
          columns_arr << ( lf[:is_default] ? { is_default: true, name: lf[:name], type_field: true } : { is_default: false, label: lf[:label], type_field: true })
        end
        columns_arr
      end
    end
  end
end
