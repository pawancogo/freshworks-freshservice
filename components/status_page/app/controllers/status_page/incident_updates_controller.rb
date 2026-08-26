# frozen_string_literal: true

require_relative './application_controller'

module StatusPage
  class IncidentUpdatesController < ApplicationController
    include TicketLoadable
    include DisruptionValidator

    before_action :load_ticket, :change_current_workspace, :check_status_page_config
    before_action :validate_disruption_id
    skip_before_action :build_object, only: :create
    skip_before_action :load_object, only: %i[show update destroy]

    around_replica_for(actions: %i[index create update destroy])

    def index
      response = ProxyService.new(params, Constants::ENDPOINTS[:incident_updates][:collection] % { incident_id: params[:incident_id] }, :GET, { host: status_page_host }).perform
      parsed_response = JSON.parse(response.body)
      unless private_api?
        add_link_header(parsed_response['meta'])
        parsed_response.delete('meta')
      end
      render_data(parsed_response, status: response.code)
    end

    def create
      response = ProxyService.new(incident_updates_params, Constants::ENDPOINTS[:incident_updates][:collection] % { incident_id: params[:incident_id] }, :POST, { host: status_page_host, run_as_user: current_user.id }).perform
      parsed_response = JSON.parse(response.body)
      render_data_with_location(parsed_response, status: response.code, location: location_path(parsed_response['incident_update']['id']))
    end

    def destroy
      response = ProxyService.new(nil, Constants::ENDPOINTS[:incident_updates][:member] % { incident_id: params[:incident_id], id: params[:id] }, :DELETE, { host: status_page_host, run_as_user: current_user.id }).perform
      parsed_response = JSON.parse(response.body)
      render_data(parsed_response, status: response.code)
    end

    def update
      response = ProxyService.new(incident_updates_params, Constants::ENDPOINTS[:incident_updates][:member] % { incident_id: params[:incident_id], id: params[:id] }, :PUT, { host: status_page_host, run_as_user: current_user.id }).perform
      parsed_response = JSON.parse(response.body)
      render_data(parsed_response, status: response.code)
    end

    private

    def disruption_source
      @ticket
    end

    def disruption_id_param
      :incident_id
    end

    def validate_filter_params
      super(%w(ticket_id status_page_id incident_id))
    end

    def incident_updates_params
      permitted_attributes = [:message, :posted_on, :status_id]
      permitted_attributes << :resolution_note if private_api?
      if private_api? && Account.current.itom_sp_asm?
        permitted_attributes << :visibility
        permitted_attributes << { notify_channels: [] } if create?
      end
      params.require(:incident_update).permit(permitted_attributes)
    end

    def location_path(incident_update_id)
      if private_api?
        ticket_status_page_incident_update_url(ticket_id: @ticket.display_id, status_page_id: current_status_page[:id], incident_id: params[:incident_id], id: incident_update_id)
      else
        api_v2_ticket_status_page_incident_update_url(ticket_id: @ticket.display_id, status_page_id: current_status_page[:id], incident_id: params[:incident_id], id: incident_update_id)
      end
    end
  end
end
