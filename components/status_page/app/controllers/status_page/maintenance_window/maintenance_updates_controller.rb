# frozen_string_literal: true

module StatusPage
  module MaintenanceWindow
    class MaintenanceUpdatesController < StatusPage::ApplicationController
      include MaintenanceWindowLoadable
      include DisruptionValidator

      around_replica_for(actions: %i[index create update destroy])
      before_action :load_maintenance_window, :change_current_workspace, :check_status_page_config
      before_action :validate_disruption_id
      skip_before_action :build_object, only: :create
      skip_before_action :load_object, only: %i[update destroy]

      def index
        response = ProxyService.new(params, StatusPage::Constants::ENDPOINTS[:maintenance_updates][:collection] % { maintenance_id: params[:maintenance_id] }, :GET, { host: status_page_host }).perform
        parsed_response = JSON.parse(response.body)
        unless private_api?
          add_link_header(parsed_response['meta'])
          parsed_response.delete('meta')
        end
        render_data(JSON.parse(response.body), status: response.code)
      end

      def create
        response = ProxyService.new(maintenance_update_params, StatusPage::Constants::ENDPOINTS[:maintenance_updates][:collection] % { maintenance_id: params[:maintenance_id] }, :POST, { host: status_page_host, run_as_user: current_user.id }).perform
        parsed_response = JSON.parse(response.body)
        render_data_with_location(parsed_response, status: response.code, location: location_path(parsed_response['maintenance_update']['id']))
      end

      def destroy
        response = ProxyService.new(nil, StatusPage::Constants::ENDPOINTS[:maintenance_updates][:member] % { maintenance_id: params[:maintenance_id], id: params[:id] }, :DELETE, { host: status_page_host, run_as_user: current_user.id }).perform
        parsed_response = JSON.parse(response.body)
        render_data(parsed_response, status: response.code)
      end

      def update
        response = ProxyService.new(maintenance_update_params, StatusPage::Constants::ENDPOINTS[:maintenance_updates][:member] % { maintenance_id: params[:maintenance_id], id: params[:id] }, :PUT, { host: status_page_host, run_as_user: current_user.id }).perform
        parsed_response = JSON.parse(response.body)
        render_data(parsed_response, status: response.code)
      end

      private

      def disruption_source
        @maintenance_window
      end

      def disruption_id_param
        :maintenance_id
      end

      def validate_filter_params(additional_fields = %w(maintenance_window_id status_page_id maintenance_id))
        super(additional_fields)
      end

      def maintenance_update_params
        permitted_attributes = [:message, :posted_on, :status_id]
        permitted_attributes << :resolution_note if private_api?
        if private_api? && Account.current.itom_sp_asm?
          permitted_attributes << :visibility
          permitted_attributes << { notify_channels: [] } if create?
        end
        params.require(:maintenance_update).permit(permitted_attributes)
      end

      def location_path(maintenance_update_id)
        if private_api?
          maintenance_window_status_page_maintenance_maintenance_update_url(maintenance_window_id: @maintenance_window.id, status_page_id: current_status_page[:id], maintenance_id: params[:maintenance_id], id: maintenance_update_id)
        else
          api_v2_maintenance_window_status_page_maintenance_maintenance_update_url(maintenance_window_id: @maintenance_window.id, status_page_id: current_status_page[:id], maintenance_id: params[:maintenance_id], id: maintenance_update_id)
        end
      end
    end
  end
end
