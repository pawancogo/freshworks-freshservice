class Integrations::AdapterController < ApplicationController

	include Itil::ServiceAuth
	include Integrations::IntegrationHelper
	
	skip_before_action :check_session, :check_privilege, :verify_authenticity_token
	before_action :validate_request?, only: [:pagerduty, :docusign, :jamf]
	before_action :validate_archived_ticket, only: [:pagerduty], if: -> { Account.current.ticket_archival? }

	INBOUND_INTEGRATIONS = ["pagerduty", "docusign", "jamf"]

	INBOUND_INTEGRATIONS.each do |app_name|
		define_method app_name do
			"Itil::Integrations::#{app_name.classify}Handler".constantize.new(params,current_account,@installed_app).notify()
			head :ok
		end
	end

	private

	def validate_request?
		@installed_app = Account.current.installed_app_data("#{params[:action]}")
		render json: {"error": "Application is not installed"}, status: 404 and return unless @installed_app
		if @installed_app.service_authentication
			jwt_token = check_auth_from_jwt(params[:auth_key])
			return head(:unauthorized) unless jwt_token
		else
			params[:auth_key] == @installed_app.configs[:inputs][:auth_key]
		end
	end

  def validate_archived_ticket
    pagerduty_id = get_pagerduty_incident_id
    integrated_resource_object = @installed_app.integrated_resources.find_by(remote_integratable_id: pagerduty_id, local_integratable_type: TicketConstants::HELPDESK_TICKET_MODEL) if pagerduty_id
    return unless integrated_resource_object
    render json: {'error': ErrorConstants::ERROR_MESSAGES[:cant_perform_action_on_archived_ticket]}, status: :forbidden and return if archived_ticket?(integrated_resource_object.local_integratable_id)
  end

  def get_pagerduty_incident_id
    if params.key?('event') && params['event'].key?('event_type')
      return params['event']['event_type'].eql?('incident.annotated') ? params['event']['data']['incident']['id'] : params['event']['data']['id']
    end
    return params['messages'][0]['incident']['id'] if params.key?('messages') && params['messages'][0].key?('event')
    return params['messages'][0]['data']['incident']['id'] if params.key?('messages') && params['messages'][0].key?('data') && params['messages'][0]['data'].key?('incident')
    nil
  end
end
