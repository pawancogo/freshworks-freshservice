# frozen_string_literal: true
module StatusPage
  module Channel
    class MaintenanceWindowsController < ApiApplicationController
      include ::Channel::Internal::InternalServicesConcern
      include WorkspaceValidator

      before_action :validate_workspace, only: [:update]

      # We are doing `@item.save!` because we are not expecting this to throw any error
      # If it does, it should throw internal server error and it will be notified to us with 5xx alerts
      def update
        if maintenance_window_params[:status_page_ref_id].blank?
          ModuleMappings::Deleter.call(source: @item)
        else
          # TODO: If status_page_ref_id is not blank, check how module_mapping needs to be updated
          @item.status_page_ref_id = maintenance_window_params[:status_page_ref_id]
          @item.save!
        end
        head(:ok)
      end

      private

      def scoper
        @current_account.change_windows.exclude_archived_ws.maintenance_windows
      end

      def maintenance_window_params
        @maintenance_window_params ||= params.require(:maintenance_window).permit(:status_page_ref_id, :workspace_id)
      end

      def feature_name
        :status_page
      end
    end
  end
end
