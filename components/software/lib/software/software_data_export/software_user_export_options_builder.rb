# frozen_string_literal: true
module Software
  module SoftwareDataExport
    class SoftwareUserExportOptionsBuilder < Export::Options::ExportOptionsBuilder
      include Cmdb::Export::ExportOptionsHelper

      DEFAULT_SOFTWARE_USER_VIEW_FOR_EXPORT = {
        id: 'all_users',
        name: 'All Users',
      }.freeze

      attr_reader :workspace_id, :application, :export_columns

      def initialize(software_user_export_params)
        super(software_user_export_params)
        @account = Account.current
        application_id = software_user_export_params[:application_id].to_i
        @application = Cmdb::Application.find_by(id: application_id)
        @export_columns = software_user_export_params[:export_columns]
        @workspace_id = Workspace.single_workspace_mode ? Workspace::PRIMARY_WORKSPACE_DISPLAY_ID : application&.workspace_id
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
        additional_options[:filter_view] = { id: DEFAULT_SOFTWARE_USER_VIEW_FOR_EXPORT[:id],  name: DEFAULT_SOFTWARE_USER_VIEW_FOR_EXPORT[:name], is_additional_filter_applied: false }
        additional_options[:columns_workspace] = build_columns_workspace(workspace_id)
        additional_options[:software] = build_software_detail
        additional_options[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
        additional_options
      end

      def build_software_detail
        {
          id: application&.id,
          name: application&.name
        }
      end
    end
  end
end
