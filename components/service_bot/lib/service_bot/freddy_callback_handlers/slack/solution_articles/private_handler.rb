# frozen_string_literal: true

class ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler
  include ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::Payload
  include ServiceBot::Message::Slack::StreamingMessageHandler

  def initialize(articles:, params:)
    @articles = articles
    @params = params
  end

  def call
    ask_user_to_check_dm_in_channel
    set_va_scope_switch_metadata_in_redis
    post_context_switch_event_to_freddy
    post_see_results_button_in_channel
    post_article_suggestions_to_dm
    post_feedback_controls_to_dm
  end

  private

  # ask user to check dm
  def ask_user_to_check_dm_in_channel
    return if @params[:channel_context][:scope].eql?('DM')
    if Account.current.slack_group_streaming?
      post_or_update_message(ask_user_to_check_dm_payload)
    else
      ServiceBot::Actions::PostMessage.new(payload: ask_user_to_check_dm_payload).call
    end
  end

  def post_see_results_button_in_channel
    return if conversational_support_enabled?
    SidekiqWorker.enqueue(ServiceBot::ExperienceHandler::PostAsyncMessageWorker, params: see_results_button_payload)
  end

  def ask_user_to_check_dm_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: Account.current.slack_group_streaming? ? channel_context : @params[:channel_context],
      template: :simple_message,
      template_params: {
        message: check_dm_message
      }
    ).channel_payload
  end

  # post article suggestions in dm
  def post_article_suggestions_to_dm
    if Account.current.mee_slack_streaming?
      post_or_update_message(post_article_suggestions_payload)
    else
      ServiceBot::Actions::PostMessage.new(payload: post_article_suggestions_payload).call
    end
  end

  def post_article_suggestions_payload
    article_suggestions.dm_payload.merge(options: ServiceBot.prevent_unfurl, reference_id: va_scope_switch_ref_id)
  end

  def public?
    false
  end

  # Since Group messages also invoke private_handler, hardcoding scope to avoid action failures in DM
  def scope
    'DM'
  end

  def see_results_button_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: @params[:channel_context],
      template: :slack_redirect_to_tab,
      template_params: template_params).channel_ephemeral_payload
  end

  def template_params
    { button_name: I18n.t('common.go_to_app'), tab_url: ServiceBot::Slack::DeepLinkUrlHelper.tab_url('messages') }
  end

  def post_context_switch_event_to_freddy
    return if dm_thread_support_enabled? || @params[:channel_context][:scope].eql?('DM')
    ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent.new(params: @params).call
  end

  def post_feedback_controls_to_dm
    SidekiqWorker.enqueue(ServiceBot::ExperienceHandler::PostAsyncMessageWorker, params: feedback_control_suggestions.dm_payload) if post_feedback_buttons?
  end

  def check_dm_message
    conversational_support_enabled? ? I18n.t('answer_bot.templates.access_control_check_dm_msg') : I18n.t('answer_bot.templates.check_dm')
  end

  def va_scope_switch_ref_id
    dm_thread_support_enabled? ? ServiceBot.va_scope_switch_ref_id(@params[:conversation_id]) : nil
  end

  def set_va_scope_switch_metadata_in_redis
    return unless dm_thread_support_enabled?
    ServiceBot::VaContextSwitchDataStore.new(params: @params).call
  end

  def dm_thread_support_enabled?
    @params[:channel_context][:scope].eql?('GROUP') && Account.current.slack_dm_thread_support? && Account.current.va_summarize_enabled?
  end

  def post_feedback_buttons?
    (conversational_support_enabled? && !dm_thread_support_enabled?) && (summary_response_status? && Account.current.virtual_agent_v3?)
  end
end
