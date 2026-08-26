# frozen_string_literal: true

class ServiceBot::Requests::MessageExtensions < ServiceBot::Request
  ACTION_HANDLER = {
    open_ticket_form: ServiceBot::Requests::ActionHandler::OpenWorkspaceForm,
    open_ticket_form_continue: ServiceBot::Requests::ActionHandler::OpenTicketForm,
    raise_incident: ServiceBot::Requests::ActionHandler::RaiseIncident
  }.with_indifferent_access

  def process_req
    response
  end

  private

  def response
    ACTION_HANDLER[action].new(params: params.merge(task_type: 'composeExtension')).call
  end

  def action
    @_action ||= params['teamsPayload']['task_action'] || params['commandId']
  end
end
