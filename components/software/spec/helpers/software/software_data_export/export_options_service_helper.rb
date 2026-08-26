# frozen_string_literal: true
module Software
  module SoftwareDataExport
    module ExportOptionsServiceHelper
      def asset_installation_export_options(asset, options = {})
        {
          "asset": {
            "id": asset&.display_id,
            "name": asset&.name
          },
          "client_ip": "127.0.0.1",
          "format": "csv",
          "columns": [
            {
              "name": "application_name",
              "is_default": true
            },
            {
              "name": "application_status_name",
              "is_default": true
            },
            {
              "name": "application_version",
              "is_default": true
            },
            {
              "name": "installation_path",
              "is_default": true
            },
            {
              "name": "installed_date",
              "is_default": true
            }
          ],
          "filters": [],
          "filter_view": {},
          "workspace_id": Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
          "columns_workspace": options[:columns_workspace_hash] || {}
        }
      end

      def software_export_options(options = {})
        {
          "client_ip": '127.0.0.1',
          "format": "csv",
          "columns": options[:columns],
          "filters": [],
          "filter_view": {
            "id": nil,
            "name": nil,
            "is_additional_filter_applied": options[:is_additional_filter_applied] || false
          },
          "workspace_id": Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
          "columns_workspace": options[:columns_workspace_hash]
        }
      end

      def software_user_export_options(application, options = {})
        {
          "format": "csv",
          "client_ip": "127.0.0.1",
          "columns": options[:columns],
          "filters": [],
          "software": {
            "id": application&.id,
            "name": application&.name
          },
          "filter_view": {
            "id": "all_users",
            "name": "All Users",
            "is_additional_filter_applied": false
          },
          "workspace_id": Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
          "columns_workspace": options[:columns_workspace_hash]
        }
      end

      def columns_workspace_hash(workspace_id)
        {
          display_id: workspace_id,
          name: @account.workspaces.find_by(display_id: workspace_id)&.name
        }
      end

      def export_columns_builder(columns)
        columns_arr = []
        columns[:default_fields].each do |df|
          columns_arr << { is_default: true, name: df[:value] }
        end
        columns[:custom_fields].each do |cf|
          columns_arr << { is_default: false, label: cf[:label] }
        end
        columns_arr
      end
    end
  end
end
