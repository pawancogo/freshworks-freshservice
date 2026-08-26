# frozen_string_literal: true

module StatusPage
  module Templates
    module MaintenanceWindow
      class MaintenanceTemplatesController < TemplatesController
        before_action :load_maintenance_window, :change_current_workspace

        private

        def load_maintenance_window
          @maintenance_window = current_account.change_windows.exclude_archived_ws.maintenance_windows.find_by(id: params[:maintenance_window_id])
          log_and_render_404 unless @maintenance_window
        end

        def change_current_workspace
          @maintenance_window.workspace.make_current
        end

        # Since there are no change related placeholders in maintenance templates, we are not passing any change data.
        def payload_data
          {}
        end

        def endpoint
          Constants::ENDPOINTS[:maintenance_templates][:member] % { id: params[:id] }
        end
      end
    end
  end
end
