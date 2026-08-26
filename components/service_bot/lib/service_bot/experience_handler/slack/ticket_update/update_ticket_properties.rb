# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Slack::TicketUpdate::UpdateTicketProperties
  include ServiceBot::ExperienceHandler::Slack::TicketFinder
  include ServiceBot::Actions::ButtonAccessHelper
  include ServiceBot::ExperienceHandler::Slack::HomeTabMetadata
  def initialize(params:)
    @params = params
  end

  def call
    update_properties_access? ? save_updated_ticket_values : show_update_ticket_properties_status_modal(message: I18n.t('answer_bot.templates.ticket_update_access_denied'))
  end

  private

  def save_updated_ticket_values
    message = update_ticket_properties ? I18n.t('answer_bot.templates.updated_ticket', updated_ticket_link: ServiceBot::Helpers::Ticket::UrlHelper.support_ticket_url(ticket), human_display_id: ticket.human_display_id) : I18n.t('answer_bot.templates.ticket_updation_failed_message')
    show_update_ticket_properties_status_modal(message: message)
  end

  def update_ticket_properties
    ticket.status = selected_option('status')
    ticket.priority = selected_option('priority')
    ticket.save
  end

  def show_update_ticket_properties_status_modal(message:)
    {
      "type": 'VIEW_UPDATE',
      "view": SlackBlockKitBuilder.new(
        template: :simple_message_modal,
        params: {
          title: I18n.t('answer_bot.templates.update_properties'),
          message: message,
          is_home_tab: home_tab_request?,
          filter_type: 'tickets',
          page: page
        }
      ).render
    }
  end
end
