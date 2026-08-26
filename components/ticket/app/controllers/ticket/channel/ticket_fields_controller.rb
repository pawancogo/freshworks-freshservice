# frozen_string_literal: true

class Ticket::Channel::TicketFieldsController < Ticket::ApplicationController
  include ServiceBotConcern

  def index
    @response_data = channel_response(payload: ticket_fields_json)
    render '/response', status: :ok
  end

  private

  # Filters that renders or redirects
  def validate_filter_params
    params.permit(*[:required, :ticket_field], * ApiConstants::DEFAULT_INDEX_FIELDS)
  end
  # Filters that renders or redirects

  def ticket_fields_json
    { supported_in_channel: !complex_form?, ticket_fields: ::Ticket::TicketFieldBlueprint.render_as_hash(ticket_fields, view: :service_bot) }
  end

  def complex_form?
    current_account.complex_incident_form?(channel: :slack)
  end

  def ticket_fields
    ServiceBot::IncidentFields.new(default_fields: default_fields).call
  end

  def default_fields
    [:default_requester, :default_subject, :default_description]
  end
end
