# frozen_string_literal: true
class ServiceBot::FreddyCallbackHandlers::Slack::Hybrid::PrivateHandler
  include ServiceBot::Message::Scope
  include ServiceBot::Message::Slack::StreamingMessageHandler

  def initialize(params:, articles:, items:, hybrid_results:)
    @params = params
    @result_articles = articles
    @result_items = items
    @hybrid_results = hybrid_results
  end

  def call
    ask_user_to_check_dm_in_channel
    post_suggestions_to_dm
  end

  private

  def ask_user_to_check_dm_in_channel
    return if dm_scope?
    ask_user_to_check_dm
    post_go_to_app_button_in_channel
  end

  def ask_user_to_check_dm
    if Account.current.slack_group_streaming?
      post_or_update_message(check_dm_payload)
    else
      ServiceBot::Actions::PostMessage.new(payload: check_dm_payload).call
    end
  end

  def post_go_to_app_button_in_channel
    SidekiqWorker.enqueue(ServiceBot::ExperienceHandler::PostAsyncMessageWorker, params: go_to_app_button_payload)
  end

  def check_dm_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: Account.current.slack_group_streaming? ? channel_context : @params[:channel_context],
      template: :simple_message,
      template_params: { message: I18n.t('answer_bot.templates.check_dm') }
    ).channel_payload
  end

  def go_to_app_button_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: @params[:channel_context],
      template: :slack_redirect_to_tab,
      template_params: { tab_url: ServiceBot::Slack::DeepLinkUrlHelper.tab_url('messages'), button_name: I18n.t('common.go_to_app') }
    ).channel_ephemeral_payload
  end

  def post_suggestions_to_dm
    if Account.current.mee_slack_streaming?
      post_or_update_message(hybrid_suggestions_payload)
    else
      ServiceBot::Actions::PostMessage.new(payload: hybrid_suggestions_payload).call
    end
  end

  def hybrid_suggestions_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: Account.current.mee_slack_streaming? ? channel_context : @params[:channel_context],
      template: :hybrid_response_list,
      template_params: hybrid_suggestions).dm_payload.merge(options: ServiceBot.prevent_unfurl)
  end

  def hybrid_suggestions
    ServiceBot::FreddyCallbackHandlers::Slack::Hybrid::Payload.new(template_params: template_params).call
  end

  def template_params
    {
      params: @params,
      result_articles: @result_articles,
      result_items: @result_items,
      hybrid_results: @hybrid_results,
      scope: 'DM'
    }
  end
end
