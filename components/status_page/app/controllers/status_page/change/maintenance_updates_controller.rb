# frozen_string_literal: true

module StatusPage
  module Change
    class MaintenanceUpdatesController < StatusPage::MaintenanceWindow::MaintenanceUpdatesController
      include ChangeLoadable

      skip_before_action :load_maintenance_window  # Skip parent's filter
      before_action :load_change, :load_maintenance_window_from_change, :change_current_workspace, :check_status_page_config
      before_action :validate_disruption_id

      private

      def validate_filter_params
        super(%w(change_id status_page_id maintenance_id))
      end

      def location_path(maintenance_update_id)
        if private_api?
          change_status_page_maintenance_maintenance_update_url(change_id: @change.display_id, status_page_id: current_status_page[:id], maintenance_id: params[:maintenance_id], id: maintenance_update_id)
        else
          api_v2_change_status_page_maintenance_maintenance_update_url(change_id: @change.display_id, status_page_id: current_status_page[:id], maintenance_id: params[:maintenance_id], id: maintenance_update_id)
        end
      end
    end
  end
end
