# frozen_string_literal: true
module StatusPage
  module Channel
    module WorkspaceValidator
      extend ActiveSupport::Concern

      included do
        private

        def validate_workspace
          # We don't need to check workspace when we're moving the incident/maintenance window from one WS to another as status_page incident/scheduled maintenance
          # will be removed and workspace_id will be the previous workspace ID of the incident/maintenance window.
          if params[cname][:status_page_ref_id].blank?
            # We need to delete workspace_id here as it'll be present in the params. This will set the ticket/maintenance window's workspace to the previous workspace
            # when workspace is moved and incident/scheduled maintenance delete callback from status page will send the previous workspace_id of the ticket/maintenance window.
            params[cname].delete(:workspace_id)
          else
            workspace = Account.current.workspaces_from_cache_by_display_ids[params[cname][:workspace_id].to_i]
            render_data({ errors: 'Workspace not found' }, status: :not_found) and return unless workspace
            render_data({ errors: 'Provided workspace does not contain this disruption' }, status: :forbidden) if workspace.display_id != @item.workspace_id
          end
        end
      end
    end
  end
end
