# frozen_string_literal: true

class ServiceBot::FreddyCallbackHandlers::Slack::ServiceItems::PublicHandler
  include ServiceBot::FreddyCallbackHandlers::Slack::ServiceItems::Payload
  include ServiceBot::FreddyCallbackHandlers::Slack::Common
  include ServiceBot::Message::Slack::AutoTicketCreationMethods
  include ServiceBot::Message::Slack::StreamingMessageHandler

  def initialize(items:, params:)
    @items = items
    @params = params
  end

  def call
    post_item_suggestions_in_channel
    sync_response_to_ticket(bot: true, reply: reply_text)
    post_feedback_controls_in_channel
  end

  private

  def post_item_suggestions_in_channel
    if Account.current.slack_group_streaming?
      post_or_update_message(post_item_suggestions_payload)
    else
      ServiceBot::Actions::PostMessage.new(payload: post_item_suggestions_payload).call
    end
  end

  def post_item_suggestions_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: Account.current.slack_group_streaming? ? channel_context : @params[:channel_context],
      template: :va_channel_service_items_suggestions_in_group,
      template_params: template_params('GROUP')
    ).channel_payload.merge(options: ServiceBot.prevent_unfurl)
  end

  def service_catalog_url
    Rails.application.routes.url_helpers.support_catalog_items_url(host: Account.current.host, protocol: 'https', trace_id: trace_id)
  end

  def post_feedback_controls_in_channel
    SidekiqWorker.enqueue(ServiceBot::ExperienceHandler::PostAsyncMessageWorker, params: feedback_controls_in_channel_payload)
  end

  def feedback_controls_in_channel_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: @params[:channel_context],
      template: :channel_feedback_controls,
      template_params: template_params('GROUP').merge(feedback_template_values)
    ).channel_ephemeral_payload
  end

  def feedback_template_values
    ServiceBot::TemplateValues::ServiceItems.new(params: params).call
  end

  def reply_text
    formatter = ServiceBot::Services::TicketReplyFormatter.new
    formatter.add_heading(I18n.t('answer_bot.templates.few_service_items_related_to_query'))

    formatter.add_service_items(items_to_display, trace_id: trace_id) if items_to_display.present?

    formatter.to_html
  end

  def params
    {
      params: @params,
      result_items: @items
    }
  end
end
