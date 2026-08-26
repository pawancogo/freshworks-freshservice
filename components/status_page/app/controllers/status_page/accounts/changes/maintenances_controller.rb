# frozen_string_literal: true

require_relative '../disruptions_controller'

module StatusPage
  module Accounts
    module Changes
      class MaintenancesController < DisruptionsController
        include ChangeLoadable

        before_action :load_change, :validate_change_not_deleted, :load_maintenance_window_from_change, :change_current_workspace

        private

        def validate_change_not_deleted
          log_and_render_404 if @change.deleted?
        end

        def entity_id
          @maintenance_window.id
        end

        def endpoint_key
          :account_maintenances
        end

        def validate_filter_params
          super(%w(change_id))
        end
      end
    end
  end
end
