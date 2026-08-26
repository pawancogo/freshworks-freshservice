# frozen_string_literal: true

module StatusPage
  module MaintenanceWindowLoadable
    extend ::ActiveSupport::Concern

    private

    def load_maintenance_window
      @maintenance_window = current_account.change_windows.exclude_archived_ws.maintenance_windows.find_by(id: params[:maintenance_window_id])
      log_and_render_404 unless @maintenance_window
    end

    def change_current_workspace
      @maintenance_window.workspace.make_current if @maintenance_window.workspace
    end
  end
end
