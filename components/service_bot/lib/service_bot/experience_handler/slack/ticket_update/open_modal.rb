# frozen_string_literal: true
class ServiceBot::ExperienceHandler::Slack::TicketUpdate::OpenModal
  include ServiceBot::ExperienceHandler::Slack::TicketFinder
  include ServiceBot::ExperienceHandler::Slack::HomeTabMetadata

  def initialize(params:)
    @params = params
  end

  def call
    open_update_properties_modal
  end

  private

  def open_update_properties_modal
    {
      "type": 'VIEW_UPDATE',
      "view": SlackBlockKitBuilder.new(
        template: :open_ticket_update_modal,
        params: template_params
      ).render
    }
  end

  private

  def template_params
    ::Ticket::TicketBlueprint.render_as_hash(ticket, view: :service_bot_update_properties_view).merge(ticket_fields_json)
  end

  def ticket_fields_json
    {
      ticket_fields: ticket_fields,
      ticket: ticket,
      is_home_tab: home_tab_request?,
      page: page
    }
  end

  def ticket_fields
    Account.current.ticket_fields.where('field_type in (?)', [:default_priority, :default_status])
  end
end
