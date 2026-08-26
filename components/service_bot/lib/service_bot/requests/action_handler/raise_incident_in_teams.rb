# frozen_string_literal: true

class ServiceBot::Requests::ActionHandler::RaiseIncidentInTeams
  include ServiceBot::Helpers::TranslationsHelper
  include ServiceBot::WorkspaceHelper
  def initialize(params:, errors: nil)
    @params = params
    @errors = errors
    @account = Account.current
    @response = ServiceBot::Responses::TaskModuleResponse.new(task_action: :open_ticket_form)
  end

  def call
    ServiceBot::TaskModuleBlueprint.render_as_json(response, view: :card_response)
  end

  private

  def response
    @response.values = values
    @response.translations = translations([:requester, :subject, :description, :submit])
    @response.template = :incident_form
    @response
  end

  def values
    {
      form_data: ServiceBot::Services::IncidentFormHandler.new(@params, @errors).build,
      meta: {
        account_id: @account.id,
        trace_id: teams_payload[:conversation_id],
        conversation_id: teams_payload[:conversation_id],
        is_helpful: teams_payload[:is_helpful],
        ask_feedback: teams_payload[:ask_feedback],
        workspace_id: current_workspace.try(:display_id),
        workspace_name: current_workspace.try(:name),
        workspace_label: workspace_label,
        back: I18n.t('back'),
        description: teams_payload[:description]
      }
    }
  end

  def teams_payload
    @params[:teamsPayload]
  end

  def current_workspace
    Workspace.current if teams_payload[:workspace_id]
  end
end
