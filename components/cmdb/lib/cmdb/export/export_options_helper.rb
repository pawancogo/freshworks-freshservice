# frozen_string_literal: true
module Cmdb
  module Export
    module ExportOptionsHelper
      private

      def build_columns_workspace(workspace_id)
        columns_workspace = {}
        return columns_workspace if Account.current.features_included?(:msp_plugin)
        columns_workspace[:display_id] = workspace_id
        columns_workspace[:name] = Account.current.workspaces.find_by(display_id: workspace_id)&.name
        columns_workspace
      end
    end
  end
end
