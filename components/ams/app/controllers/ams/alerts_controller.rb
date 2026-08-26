# frozen_string_literal: true

require_relative './application_controller'

module Ams
  class AlertsController < ApplicationController
    before_action :ticket_params, only: :ticket
    before_action :validate_mi_create, only: :ticket, if: :mi_create?
    before_action :validate_ticket, only: %i[bulk_update attach detach]

    def show
      @response = ProxyService.new(params, "#{ENDPOINTS[cname.to_sym]}/#{params[:id]}", :GET, { accessible_workspace_ids: user_privileged_workspaces }).perform
      parsed_response[:alert] = format_alert(parsed_response[:alert])
      render_response(parsed_response.to_json)
    end

    def index
      endpoint = params[:view].present? ? "#{ENDPOINTS[:filter]}?view=#{params[:view]}" : ENDPOINTS[:filter]
      @response = ProxyService.new(params, endpoint, :GET, { accessible_workspace_ids: user_privileged_workspaces }).perform
      parsed_response[:alerts] = format_alerts(parsed_response[:alerts])
      render_response(parsed_response.to_json)
    end

    def update
      @response = ProxyService.new(params, "#{ENDPOINTS[cname.to_sym]}/#{params[:id]}", :PUT, { accessible_workspace_ids: user_privileged_workspaces(privilege: :manage_alerts) }).perform
      parsed_response[:alert] = format_alert(parsed_response[:alert])
      render_response(parsed_response.to_json)
    end

    def destroy
      # Params are passed as {} coz proxy service needs to be updated and has more impacts. will do it later
      ProxyService.new({}, "#{ENDPOINTS[cname.to_sym]}/#{params[:id]}", :DELETE, { accessible_workspace_ids: user_privileged_workspaces(privilege: :manage_alerts) }).perform
      head :no_content
    end

    def tags
      @response = ProxyService.new(params, ENDPOINTS[:tags], :GET, { accessible_workspace_ids: user_privileged_workspaces }).perform
      render_response(@response.body)
    end

    def alert_resource
      @response = ProxyService.new(params, ENDPOINTS[:resource], :GET, { accessible_workspace_ids: user_privileged_workspaces }).perform
      render_response(@response.body)
    end

    def logs
      @response = ProxyService.new(params, ENDPOINTS[:alert_logs] % {id: params[:id]}, :GET, { accessible_workspace_ids: user_privileged_workspaces }).perform
      render_response(@response.body)
    end

    def activities
      @response = ProxyService.new(params, ENDPOINTS[:alert_activities] % {id: params[:id]}, :GET, { accessible_workspace_ids: user_privileged_workspaces }).perform
      render_response(@response.body)
    end

    def ticket
      @ticket = Ams::TicketService::Create.new(@ticket_params).call
      if @ticket.valid?
        ticket_data = @ticket.as_json
        @json_response = ticket_json(ticket_data['helpdesk_ticket'])
        render '/json_response'
      else
        render_errors(@ticket.errors)
      end
    end

    def bulk_update
      @response = ProxyService.new(bulk_update_payload, ENDPOINTS[:bulk_update], :PUT, { accessible_workspace_ids: user_privileged_workspaces(privilege: :manage_alerts) }).perform
      render_response(@response.body)
    end

    def bulk_destroy
      # Params are passed as {} coz proxy service needs to be updated and has more impacts. will do it later
      # workspace_ids is sent to ams, in order to check the user privilege in ams
      ProxyService.new({}, ENDPOINTS[:bulk_destroy] % { ids: params[:ids] }, :DELETE, { accessible_workspace_ids: user_privileged_workspaces(privilege: :manage_alerts) }).perform
      head :no_content
    end

    def attach
      @response = ProxyService.new(params, "#{ENDPOINTS[cname.to_sym]}/#{params[:id]}/attach", :PUT).perform
      head :no_content
    end

    def detach
      @response = ProxyService.new(detach_params, "#{ENDPOINTS[cname.to_sym]}/#{params[:id]}/detach", :PUT, { accessible_workspace_ids: user_privileged_workspaces(privilege: :manage_alerts) }).perform
      head :no_content
    end

    def unarchive
      @response = ProxyService.new({}, "#{ENDPOINTS[cname.to_sym]}/#{params[:id]}/unarchive", :PUT, { accessible_workspace_ids: user_privileged_workspaces(privilege: :manage_alerts) }).perform
      head :no_content
    end

    private

    def validate_filter_params
      params.permit(*Constants::INDEX_FIELDS, *ApiConstants::DEFAULT_INDEX_FIELDS)
      @filter = FilterValidation.new(params, nil, true)
      render_errors(@filter.errors, @filter.error_options) unless @filter.valid?
    end

    def ticket_params
      @ticket_params = params[cname].permit(*Constants.ticket_params, *ApiConstants::DEFAULT_PARAMS)
      @ticket_params[:actual_description] = @ticket_params.delete(:description)
      @ticket_params[:tags] = @ticket_params[:tags] if @ticket_params[:tags].present?
    end

    def validate_ticket
      # ESM-TODO : Clean up this, after FE fixes the params for alerts detach
      incident_id = params[:incident_id] || params.dig(:alerts, :incident_id)
      return if incident_id.nil?
      @ticket ||= current_account.tickets.find_by(display_id: incident_id)
      render_errors({message: 'No such incident is found' }, {code: :unprocessable_entity}) and return unless @ticket
      render_errors({message: 'Unauthorized' }, {code: :unauthorized}) unless api_current_user.has_ticket_permission?(@ticket)
    end

    def bulk_update_payload
      update_field = @ticket.present? ? :incident_id : :state
      {
        update_field: update_field,
        alerts: {
          ids: params[cname][:alerts][:ids]
        }.merge(update_field.eql?(:incident_id) ? {incident_id: @ticket.display_id, incident_ref_id: @ticket.id, incident_human_display_id: @ticket.human_display_id } : {}),
      }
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

    def format_alerts(alerts)
      acknowledged_ids = alerts.map { |alert| alert[:acknowledged_by] }
      acknowledged_ids.uniq!
      acknowledged_users = User.where(id: acknowledged_ids).select(*User.name_only.select_values).each_with_object({}) do |user, hash|
        hash[user.id] = user.name
      end
      alerts.each do |alert|
        alert[:acknowledged_by_name] = alert[:acknowledged_by] ? acknowledged_users[alert[:acknowledged_by].to_i] : nil
      end
    end

    def format_alert(alert)
      alert[:acknowledged_by_name] = User.find_by(id: alert[:acknowledged_by])&.name
      alert
    end

    def parsed_response
      @parsed_response ||= JSON.parse(@response.body).deep_symbolize_keys!
    end

    # NOTE: incident_workspace_id is not stored anywhwere in AMS microservice
    # However, its being sent for Alert Grouping - detach alert feedback
    def detach_params
      params.tap { |h| h[:incident_workspace_id] = @ticket.workspace_id }
    end

    def validate_mi_create
      render_errors({ error: 'Major Incident not enabled' }, { code: :unprocessable_entity }) and return unless Account.current.features_included?(:major_incident)
      render_errors({ error: 'Forbidden' }, { code: :forbidden }) unless api_current_user.privilege?(:mi_create, options: { workspace_id: params[:workspace_id] })
    end

    def mi_create?
      params['ticket_type'] == TICKET_TYPE[:major_incident]
    end
  end
end
