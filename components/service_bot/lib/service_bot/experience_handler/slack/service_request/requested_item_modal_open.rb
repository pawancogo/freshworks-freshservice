# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Slack::ServiceRequest::RequestedItemModalOpen
  include SlackBlockKitHelpers::TicketHelper
  include ServiceBot::ExperienceHandler::Slack::ServiceRequest::ModalParamsHelper
  include ServiceBot::ExperienceHandler::Slack::ServiceRequest::ModalObjectsHelper
  include ServiceBot::ExperienceHandler::Slack::ServiceRequest::PlaceRequestError
  include ServiceBot::ExperienceHandler::Slack::ModalStateHelper

  def initialize(params:)
    @params = params
  end

  def call
    case
    when servicebot_thread.present?
      ticket_exists_for_thread_view
    when item.present?
      send_freddy_feedback
      response
    else
      item_not_found_view
    end
  end

  private

  def response
    {
      'user_id_type': 'PROFILE_UNIQUE_ID',
      'user_id': User.current.email,
      'type': 'VIEW_UPDATE',
      'view': requested_item_modal
    }
  end

  def requested_item_modal
    ServiceBot::ExperienceHandler::Slack::ServiceRequest::OpenModal.new(params: @params).call
  end

  def servicebot_thread
    @_servicebot_thread ||= ServicebotThread.non_auto_ticket.find_by(thread_id: parent_thread_id)
  end

  def ticket_exists_for_thread_view
    {
      'type': 'VIEW_UPDATE',
      'view': SlackBlockKitBuilder.new(params: template_params, template: 'simple_message_modal').render
    }
  end

  def template_params
    {
      message: I18n.t('answer_bot.templates.ticket_thread_exists', ticket_url: "<#{ServiceBot::Slack::DeepLinkUrlHelper.tab_url('home')}|#{servicebot_thread.threadable.human_display_id}>"),
      title: I18n.t('integrations.slack_template.create_ticket')
    }
  end

  def parent_thread_id
    @params.dig(:action_block, :payload, :message, :threadTs)
  end

  def send_freddy_feedback
    return unless preserved_context['freddy_feedback']
    ServiceBot::Freddy::Feedback.new(trace_id: preserved_context['message_id'], property: preserved_context['freddy_feedback'], params: freddy_feedback).call
  end

  def freddy_feedback
    { conversation_id: preserved_context['conversation_id'], event_source: ServiceBot::EVENT_SOURCE[:slack] }
  end
end
