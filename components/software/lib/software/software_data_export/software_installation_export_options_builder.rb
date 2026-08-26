# frozen_string_literal: true
module Software
  module SoftwareDataExport
    class SoftwareInstallationExportOptionsBuilder < Export::Options::ExportOptionsBuilder
      include Cmdb::Export::ExportOptionsHelper
      attr_reader :workspace_id, :export_columns, :application

      def initialize(software_user_export_params)
        super(software_user_export_params)
        @account = Account.current
        application_id = software_user_export_params[:application_id].to_i
        @application = Cmdb::Application.find_by(id: application_id)
        @export_columns = software_user_export_params[:export_columns]
        @workspace_id = Workspace.single_workspace_mode ? Workspace::PRIMARY_WORKSPACE_DISPLAY_ID : application.workspace_id
      end

      private

      def build_software_detail
        {
          id: application.id,
          name: application.name
        }
      end

      def build_columns
        return [] if export_columns.blank?

        columns = []
        export_columns[:default_fields].each do |df|
          columns << { is_default: true, name: df[:value] }
        end
        export_columns[:custom_fields].each do |cf|
          columns << { is_default: false, label: cf[:label] }
        end
        columns
      end

      def build_additional_options
        {
          filter_view: {},
          columns_workspace: build_columns_workspace(workspace_id),
          workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
          software: build_software_detail
        }
      end
    end
  end
end
