# frozen_string_literal: true

module StatusPage
  module MaintenanceWindow
    class MaintenancesController < StatusPage::ApplicationController
      include MaintenanceWindowLoadable
      include DisruptionValidator

      around_replica_for(actions: %i[show update])
      before_action :load_maintenance_window, :change_current_workspace, :check_status_page_config
      before_action :validate_disruption_id, only: %i[show update destroy]
      skip_before_action :build_object, only: :create
      skip_before_action :load_object, only: %i[show update destroy]

      def show
        response = ProxyService.new(nil, StatusPage::Constants::ENDPOINTS[:maintenances][:member] % { id: params[:id] }, :GET, { host: status_page_host }).perform
        render_data(JSON.parse(response.body), status: response.code)
      end

      def create
        response = ProxyService.new(maintenance_params, StatusPage::Constants::ENDPOINTS[:maintenances][:collection], :POST, { host: status_page_host, run_as_user: current_user.id }).perform
        parsed_response = JSON.parse(response.body)
        maintenance_id = parsed_response['maintenance']['id']

        if ModuleMappings::Creator.call(source: @maintenance_window, status_page_id: current_status_page[:id], disruption_id: maintenance_id)
          render_data_with_location(parsed_response, status: :created, location: location_path(maintenance_id))
        else
          render_custom_errors(@maintenance_window)
        end
      end

      def destroy
        ProxyService.new(nil, StatusPage::Constants::ENDPOINTS[:maintenances][:member] % { id: params[:id] }, :DELETE, { host: status_page_host, run_as_user: current_user.id }).perform
        ModuleMappings::Deleter.call(source: @maintenance_window, mapping: @module_mapping) ? (head :no_content) : render_custom_errors(@maintenance_window)
      end

      def update
        response = ProxyService.new(maintenance_params, StatusPage::Constants::ENDPOINTS[:maintenances][:member] % { id: params[:id] }, :PUT, { host: status_page_host, run_as_user: current_user.id }).perform
        parsed_response = JSON.parse(response.body)
        render_data(parsed_response, status: response.code)
      end

      private

      def disruption_source
        @maintenance_window
      end

      def maintenance_params
        params.require(:maintenance).permit(*permitted_params).tap do |params|
          params[:external_display_id] = @maintenance_window.id if create?
        end
      end

      def permitted_params
        common_params = [:title, :description, :started_at, :ended_at, { notifications: [:id, :trigger, { options: [:value] }] }]
        common_params << :skip_auto_close_on_end_date

        if private_api?
          common_params << { notify_channels: [] } if Account.current.itom_sp_asm?
          common_params.concat([{ impacted_services: [] }])
        else
          common_params.concat([{ impacted_services: [:id, :status] }])
        end
      end

      def location_path(maintenance_id)
        if private_api?
          maintenance_window_status_page_maintenance_url(maintenance_window_id: @maintenance_window.id, status_page_id: current_status_page[:id], id: maintenance_id)
        else
          api_v2_maintenance_window_status_page_maintenance_url(maintenance_window_id: @maintenance_window.id, status_page_id: current_status_page[:id], id: maintenance_id)
        end
      end
    end
  end
end
