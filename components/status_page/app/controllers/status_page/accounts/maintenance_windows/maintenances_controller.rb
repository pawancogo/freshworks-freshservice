# frozen_string_literal: true

require_relative '../disruptions_controller'

module StatusPage
  module Accounts
    module MaintenanceWindows
      class MaintenancesController < DisruptionsController
        include MaintenanceWindowLoadable

        before_action :load_maintenance_window, :change_current_workspace

        private

        def entity_id
          @maintenance_window.id
        end

        def endpoint_key
          :account_maintenances
        end

        def validate_filter_params
          super(%w(maintenance_window_id))
        end
      end
    end
  end
end
