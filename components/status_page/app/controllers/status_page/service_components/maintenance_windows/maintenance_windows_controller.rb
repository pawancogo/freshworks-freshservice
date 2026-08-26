# frozen_string_literal: true

module StatusPage
  module ServiceComponents
    module MaintenanceWindows
      class MaintenanceWindowsController < ::StatusPage::ServiceComponents::ServicesController
        include ::StatusPage::MaintenanceWindowLoadable
        before_action :load_maintenance_window, :change_current_workspace, :check_status_page_config

        private

        def service_component_identifiers
          @service_component_identifiers ||= begin
            impacted_services = ::Change::ChangeWindows::ImpactedServicesFetcher.new(
              change_window: @maintenance_window
            ).call
            impacted_services&.pluck(:display_id) || []
          end
        end

        def itam_service_component_identifiers
          associated_change_ids = @maintenance_window.itil_changes.ids
          # Fetch impacted services for all changes under the maintenance window
          Account.current.cmdb_requests.where(requestable_id: associated_change_ids, requestable_type: 'Itil::Change').pluck(:item_id).uniq!
        end
      end
    end
  end
end
