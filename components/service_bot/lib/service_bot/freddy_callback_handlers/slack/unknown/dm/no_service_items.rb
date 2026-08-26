# frozen_string_literal: true
class ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::NoServiceItems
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
      template_params: template_params
    ).dm_payload
  end

  def message
    Account.current.va_summarize_enabled? ? I18n.t('answer_bot.templates.si_intent_unknown_message') : I18n.t('answer_bot.templates.no_relevant_results_found_message')
  end

  def feedback_controls
    {
      search_solution_articles: @params[:channel_context][:intent_preferences][:solution_articles_enabled],
      search_on_portal: true
    }
  end

  def template_params
    template_common_values('DM', feedback_property: 'catalog_items').merge(feedback_controls:  Account.current.va_summarize_enabled? ? {} : feedback_controls, message: message)
  end
end
