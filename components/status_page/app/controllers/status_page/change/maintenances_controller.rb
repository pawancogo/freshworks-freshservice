# frozen_string_literal: true

module StatusPage
  module Change
    class MaintenancesController < MaintenanceWindow::MaintenancesController
      include ChangeLoadable

      skip_before_action :load_maintenance_window  # Skip parent's filter
      before_action :load_change, :load_maintenance_window_from_change, :change_current_workspace, :check_status_page_config
      before_action :validate_disruption_id, only: %i[show update destroy]

      private

      def location_path(maintenance_id)
        if Current.private_api?
          change_status_page_maintenance_url(change_id: @change.display_id, status_page_id: current_status_page[:id], id: maintenance_id)
        else
          api_v2_change_status_page_maintenance_url(change_id: @change.display_id, status_page_id: current_status_page[:id], id: maintenance_id)
        end
      end
    end
  end
end
