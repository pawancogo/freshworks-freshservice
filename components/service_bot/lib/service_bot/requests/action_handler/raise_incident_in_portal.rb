# frozen_string_literal: true

class ServiceBot::Requests::ActionHandler::RaiseIncidentInPortal
  include ServiceBot::Helpers::TranslationsHelper
  include ServiceBot::WorkspaceHelper
  def initialize(params:)
    @params = params
    @account = Account.current
    @response = ServiceBot::Responses::TaskModuleResponse.new(task_action: :open_ticket_form)
  end

  def call
    ServiceBot::TaskModuleBlueprint.render_as_json(response, view: :card_response)
  end

  private

  def response
    @response.values = values
    @response.translations = translations([:raise_a_ticket, :raise_incident_in_portal], query_text: query_text)
    @response.template = :raise_incident_in_portal
    @response
  end

  def values
    {
      meta:
        {
          new_ticket_url: new_ticket_url,
          workspace_id: current_workspace.try(:display_id),
          workspace_name: current_workspace.try(:name),
          workspace_label: workspace_label,
          back: I18n.t('back'),
          description: query_text
        }
    }
  end

  def new_ticket_url
    Rails.application.routes.url_helpers.new_support_ticket_url(url_params)
  end

  def teams_payload
    @params[:teamsPayload]
  end

  def query_text
    teams_payload[:description]
  end

  def current_workspace
    Workspace.current if workspace_id
  end

  def workspace_id
    teams_payload[:workspace_id]
  end

  def url_params
    (Account.current.support_v2? && workspace_id.present? && current_workspace.try(:active?)) ? common_url_params.merge!({ workspace_id: workspace_id }) : common_url_params
  end

  def common_url_params
    {
      host: Account.current.host,
      protocol: 'https',
      query_text: query_text,
      trace_id: teams_payload[:trace_id],
      is_helpful: teams_payload[:is_helpful],
      description: query_text,
      conversation_id: teams_payload[:conversation_id]
    }
  end
end
