# frozen_string_literal: true

module StatusPage
  module Templates
    module Change
      class MaintenanceTemplatesController < Templates::MaintenanceWindow::MaintenanceTemplatesController
        before_action :load_change, :load_maintenance_window, :change_current_workspace

        private

        def load_change
          @change = current_account.itil_changes.permissible(current_user).find_by(display_id: params[:change_id])
          log_and_render_404 unless @change
        end

        def load_maintenance_window
          @maintenance_window = @change.change_window
          log_and_render_404 unless @maintenance_window
        end

        def change_current_workspace
          @change.workspace.make_current
        end
      end
    end
  end
end
