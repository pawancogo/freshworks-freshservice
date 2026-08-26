# frozen_string_literal: true

require_relative './application_controller'

module Ams
  class TicketsController < ApplicationController
    skip_before_action :check_privilege, :check_user_workspace, only: [:index, :search]
    before_action :validate_search_params, only: :search
    before_action :ticket_params, only: :create
    before_action :validate_mi_create, only: :create, if: :mi_create?

    def index
      render_view(::Ticket::TicketBlueprint, tickets, 200, { view: :ams_basic, root: :tickets })
    end

    def search
      render_view(::Ticket::TicketBlueprint, search_result, 200, { view: :ams_search, root: :tickets })
    end

    # GET /api/_/alert-management/tickets/:id/alerts
    def alerts
      @response = ProxyService.new(ticket_filter_params, "#{Ams::Constants::CHANNEL_ENDPOINTS[:alerts]}", :GET).perform
      render_response(@response.body)
    end

    # POST /api/_/alert-management/tickets
    def create
      @ticket = Ams::TicketService::Create.new(@ticket_params).call
      if @ticket.valid?
        ticket_data = @ticket.as_json
        @json_response = ticket_json(ticket_data['helpdesk_ticket'])
        render '/json_response'
      else
        render_errors(@ticket.errors)
      end
    end

    private

    def ticket_id
      params[:id]
    end

    def ticket_filter_params
      if incident_id_index.present?
        filter_params[incident_id_index]['value'] = [ticket_id]
      else
        filter_params << incident_id_filter
      end

      params[:filter] = filter_params.to_json
      params
    end

    def incident_id_filter
      { 'value' => [ticket_id], 'condition' => 'incident_id', 'operator' => 'is_in' }
    end

    def incident_id_index
      @incident_id_index ||= filter_params.find_index { |filter| filter['condition'] == 'incident_id' }
    end

    def filter_params
      @filter_params ||= JSON.parse(CGI.unescape(params[:filter] || '[]'))
    end

    def ticket_params
      @ticket_params = params[cname].permit(*Constants.ticket_params, *ApiConstants::DEFAULT_PARAMS)
      @ticket_params[:actual_description] = @ticket_params.delete(:description)
    end

    def ticket_json(ticket)
      {
        alert_ticket: {
          id: ticket['id'],
          subject: ticket['subject'],
          priority: ticket['priority'],
          requester_id: ticket['requester_id'],
          status: ticket['status'],
          description: ticket['description'],
          tags: ticket['tags'],
          group_id: ticket['group_id'],
          display_id: ticket['display_id']
        }
      }.to_json
    end

    def validate_mi_create
      render_errors({ error: 'Major Incident not enabled' }, { code: :unprocessable_entity }) and return unless Account.current.features_included?(:major_incident)
      render_errors({ error: 'Forbidden' }, { code: :forbidden }) unless api_current_user.privilege?(:mi_create, options: { workspace_id: params[:workspace_id] })
    end

    def mi_create?
      params['ticket_type'] == TICKET_TYPE[:major_incident]
    end

    def validate_filter_params
      render_errors({ errors: 'Invalid query params'}) and return unless params[:ids]
      @ticket_ids = JSON.parse(params[:ids])
    rescue JSON::ParserError => e
      Rails.logger.error("Error occurred while parsing params with message #{e.message}")
      render_errors({ errors: 'Incorrect field format'})
      return false
    end

    def tickets
      Account.current.tickets.where(display_id: @ticket_ids)
    end

    def validate_search_params
      render_errors({ errors: 'Missing filter params'}) and return unless params[:filter]
      params.permit(*Constants::INDEX_FIELDS, *ApiConstants::DEFAULT_INDEX_FIELDS)
      validator = TicketSearchValidation.new(search_params)
      render_custom_errors(validator, true) unless validator.valid?
    end

    def search_result
      TicketSearchService.new(params: search_params).call
    end

    def search_params
      @_search_params ||= begin
        conditions = params[:filter].gsub(/['\"]/, '').split('AND')
        conditions.each_with_object({}) do |condition, result|
          key, value = condition.split(':').map(&:strip)
          result[key] = value
        end
      end
    end
  end
end
