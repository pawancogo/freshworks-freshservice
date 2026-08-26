# frozen_string_literal: true
module Software
  module SoftwareDataExport
    class SoftwareExportOptionsBuilder < Export::Options::ExportOptionsBuilder
      include Cmdb::Export::ExportOptionsHelper

      attr_reader :filter_param, :workspace_id, :export_columns

      def initialize(software_export_params)
        super(software_export_params)
        @account = Account.current
        @filter_param = JSON.parse(software_export_params[:filter])
        @export_columns = software_export_params[:export_columns]
        @workspace_id = extract_workspace_id_from_export_filter_params
      end

      private

      def extract_workspace_id_from_export_filter_params
        return Workspace::PRIMARY_WORKSPACE_DISPLAY_ID if Workspace.single_workspace_mode
        workspace_filter = filter_param.detect { |filter| filter['condition'] == 'workspace_id' }
        workspace_filter.present? ? workspace_filter['value'].to_i : Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      end

      def build_columns
        columns = []
        export_columns[:default_fields].each do |df|
          columns << { is_default: true, name: df[:value]}
        end
        export_columns[:custom_fields].each do |df|
          columns << { is_default: false, label: df[:label]}
        end
        columns
      end

      def build_additional_options
        additional_options = {}
        additional_options[:filter_view] = { id: nil, name: nil, is_additional_filter_applied: filter_param.present? }
        additional_options[:columns_workspace] = build_columns_workspace(workspace_id)
        additional_options[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
        additional_options
      end
    end
  end
end
