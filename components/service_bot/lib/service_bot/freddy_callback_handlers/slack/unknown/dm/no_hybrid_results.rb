# frozen_string_literal: true
class ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::NoHybridResults
  include ServiceBot::FreddyCallbackHandlers::Slack::Common
  include ServiceBot::Message::Slack::StreamingMessageHandler
  def initialize(params:)
    @params = params
  end

  def call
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
      template_params: template_common_values('DM').merge(feedback_controls: feedback_controls, message: I18n.t('answer_bot.templates.no_relevant_results_found_message'))
    ).dm_payload
  end

  def feedback_controls
    {
      search_on_portal: true
    }
  end
end
