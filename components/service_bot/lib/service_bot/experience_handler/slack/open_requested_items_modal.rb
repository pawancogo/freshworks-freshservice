# frozen_string_literal: true
class ServiceBot::ExperienceHandler::Slack::OpenRequestedItemsModal
  include ServiceBot::ExperienceHandler::Slack::ModalStateHelper
  include ArchivalConcern

  def initialize(params:)
    @params = params
  end

  def call
    return unless ticket
    (ticket.requested_catalog_items_from_non_archived_ws.size > 0) ? success_view : error_view
  end

  def success_view
    {
      "type": 'VIEW_UPDATE',
      "view": SlackBlockKitBuilder.new(params: template_params, template: :open_ticket_requested_items_modal).render
    }
  end

  def error_view
    {
      "type": 'VIEW_UPDATE',
      "view": SlackBlockKitBuilder.new(params: error_view_data, template: :simple_message_modal).render
    }
  end

  def ticket
    return unless ticket_id
    @_ticket ||= ( Helpdesk::Ticket.find_by(display_id: ticket_id) || fetch_archived_entity(ticket_id, true))
  end

  def ticket_id
    @_ticket_id ||= button_action_value['ticket_id']
  end

  def requested_items
    ticket.as_blueprint(view: :ticket_requested_items).deep_symbolize_keys!
  end

  def error_view_data
    {
      title: I18n.t('answer_bot.slack.requested_items'),
      message: I18n.t('itil.tabs.no_requested_items')
    }
  end

  def template_params
    requested_items.merge(
      { more_requested_items_text: I18n.t("answer_bot.slack.more_requested_items_text"),
        requested_items_url: "#{ServiceBot::Helpers::Ticket::UrlHelper.support_ticket_url(ticket)}#requested_items"
      }
    )
  end
end
