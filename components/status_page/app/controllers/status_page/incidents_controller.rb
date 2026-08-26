# frozen_string_literal: true

require_relative './application_controller'

module StatusPage
  class IncidentsController < ApplicationController
    include TicketLoadable
    include DisruptionValidator

    before_action :load_ticket, :change_current_workspace, :check_status_page_config
    before_action :validate_disruption_id, only: %i[show update destroy]
    skip_before_action :build_object, only: :create
    skip_before_action :load_object, only: %i[show update destroy]
    before_action :validate_ticket_type, :validate_ticket_status, only: :create

    around_replica_for(actions: %i[show update])

    def show
      response = ProxyService.new(nil, Constants::ENDPOINTS[:incidents][:member] % { id: params[:id] }, :GET, { host: status_page_host }).perform
      render_data(JSON.parse(response.body), status: response.code)
    end

    def create
      response = ProxyService.new(incident_params, Constants::ENDPOINTS[:incidents][:collection], :POST, { host: status_page_host, run_as_user: current_user.id }).perform
      parsed_response = JSON.parse(response.body)
      incident_id = parsed_response['incident']['id']

      if ModuleMappings::Creator.call(source: @ticket, status_page_id: current_status_page[:id], disruption_id: incident_id)
        render_data_with_location(parsed_response, status: :created, location: location_path(incident_id))
      else
        render_custom_errors(@ticket)
      end
    end

    def destroy
      ProxyService.new(nil, Constants::ENDPOINTS[:incidents][:member] % { id: params[:id] }, :DELETE, { host: status_page_host, run_as_user: current_user.id }).perform
      ModuleMappings::Deleter.call(source: @ticket, mapping: @module_mapping) ? (head :no_content) : render_custom_errors(@ticket)
    end

    def update
      response = ProxyService.new(incident_params, Constants::ENDPOINTS[:incidents][:member] % { id: params[:id] }, :PUT, { host: status_page_host, run_as_user: current_user.id }).perform
      parsed_response = JSON.parse(response.body)
      render_data(parsed_response, status: response.code)
    end

    private

    def disruption_source
      @ticket
    end

    def incident_params
      if create?
        params.require(:incident).permit(*common_params).tap do |p|
          p[:external_display_id] = @ticket.display_id
        end
      else
        params.require(:incident).permit(*common_params, :ended_at, :status)
      end
    end

    def common_params
      permitted = [:title, :description, :started_at, { impacted_services: [%i[id status]] }]
      permitted << { notify_channels: [] } if private_api? && Account.current.itom_sp_asm?
      permitted
    end

    def location_path(incident_id)
      if private_api?
        ticket_status_page_incident_url(ticket_id: @ticket.display_id, status_page_id: current_status_page[:id], id: incident_id)
      else
        api_v2_ticket_status_page_incident_url(ticket_id: @ticket.display_id, status_page_id: current_status_page[:id], id: incident_id)
      end
    end

    def validate_ticket_status
      render_data({code: I18n.t('application_errors.bad_request'), message: I18n.t('ticket.status_page.publish_closed_ticket')}, status: 400) unless @ticket.active?
      render_data({code: I18n.t('application_errors.bad_request'), message: I18n.t('ticket.status_page.publish_spam_ticket')}, status: 400) unless @ticket.visible?
    end

    def validate_ticket_type
      render_data({code: I18n.t('application_errors.bad_request'), message: I18n.t('ticket.status_page.invalid_ticket')}, status: 400) unless @ticket.status_page_ticket?
    end
  end
end
