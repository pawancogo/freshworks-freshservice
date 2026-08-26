# frozen_string_literal: true

module ServiceBot::Helpers
  module IncidentActionsHelper
    INCIDENT_ACTIONS_HANDLER = {
      construct_incident_info: ServiceBot::Requests::ActionHandler::OpenTicketForm, # remove later in 60 days
      open_ticket_form: ServiceBot::Requests::ActionHandler::OpenTicketForm,
      raise_incident: ServiceBot::Requests::ActionHandler::RaiseIncident
    }.with_indifferent_access

    def perform_incident_action
      INCIDENT_ACTIONS_HANDLER[@action].new(params: params).call
    end
  end
end
