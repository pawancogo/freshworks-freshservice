# frozen_string_literal: true

class ServiceBot::Requests::ActionHandler::OpenTicketForm
  include ServiceBot::Helpers::TranslationsHelper
  include ServiceBot::WorkspaceHelper
  def initialize(params:)
    @params = params
    @params = @params.to_h.with_indifferent_access if @params.respond_to?(:to_h)
    @account = Account.current
    set_current_workspace
  end

  def call
    complex_form? ? raise_incident_in_portal : raise_incident_in_teams
  end

  private

  def raise_incident_in_portal
    ServiceBot::Requests::ActionHandler::RaiseIncidentInPortal.new(params: transformed_params).call
  end

  def raise_incident_in_teams
    ServiceBot::Requests::ActionHandler::RaiseIncidentInTeams.new(params: transformed_params).call
  end

  def complex_form?
    @account.complex_incident_form?(channel: :msteams)
  end

  def transformed_params
    @params.deep_merge(
      teamsPayload: {
        description: query_text,
        requester: requester
      }
    )
  end

  def requester
    @params[:meta][:message_owner_emailId].presence || User.current.email
  end

  def query_text
    @_query_text ||= RailsSanitizer.full_sanitizer.sanitize(@params[:teamsPayload][:query_text]).gsub('&nbsp;', '').squish
  end
end
