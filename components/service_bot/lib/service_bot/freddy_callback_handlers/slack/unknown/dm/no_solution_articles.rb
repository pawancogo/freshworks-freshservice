# frozen_string_literal: true
class ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::NoSolutionArticles
  include ServiceBot::FreddyCallbackHandlers::Slack::Common
  include ServiceBot::Message::Slack::StreamingMessageHandler
  def initialize(params:)
    @params = params
  end

  def call
    conv_summary_from_freddy
    post_cant_find_anything
  end

  private

  def post_cant_find_anything
    if Account.current.mee_slack_streaming?
      post_or_update_message(cant_find_anything_payload)
    else
      ServiceBot::Actions::PostMessage.new(payload: cant_find_anything_payload).call
    end
  end

  def cant_find_anything_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: Account.current.mee_slack_streaming? ? channel_context : @params[:channel_context],
      template: :cant_find_anything_template,
      template_params: template_common_values('DM', feedback_property: 'solutions').merge(feedback_controls: feedback_controls, message: message)
    ).dm_payload
  end

  def feedback_controls
    chatgpt_enabled? ? { agent_live_handover: Account.current.mee_agent_live_handover? } : { search_service_items: @params[:channel_context][:intent_preferences][:service_items_enabled], search_on_portal: true }
  end

  def message
    chatgpt_enabled? ? Account.current.mee_agent_live_handover? ? I18n.t('answer_bot.templates.raise_ticket_or_live_agent') : I18n.t('answer_bot.templates.raise_a_ticket_message') : I18n.t('answer_bot.templates.no_relevant_results_found_message')
  end
end
