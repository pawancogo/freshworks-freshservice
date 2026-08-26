# frozen_string_literal: true

module Ams
  module Channel
    class MaintenanceWindowAssociatedServicesController < Ams::ChannelController
      include Ams::Channel::AssociatedServiceConcern

      before_action :load_maintenance_window

      # GET /api/channel/alert-management/maintenance-windows/:id/associated-services
      def index
        result = Ams::MaintenanceWindows::AssociatedServicesFetcher.new(
          change_window: @change_window,
          page: params[:page],
          per_page: params[:per_page]
        ).call
        render_associated_services_result(result)
      end

      private

      # MW is addressed by primary `id` (not `display_id`) and is not in
      # Itil::ApiChildObjectConstants::PARENT_MAPPING. Scope to maintenance_windows
      # so blackout/cab_meeting ids 404 cleanly.
      def load_maintenance_window
        @change_window = current_account.change_windows.maintenance_windows.find_by(id: params[:id])
        log_and_render_404 unless @change_window
      end
    end
  end
end
