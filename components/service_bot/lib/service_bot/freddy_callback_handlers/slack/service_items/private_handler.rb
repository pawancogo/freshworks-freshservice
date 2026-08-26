# frozen_string_literal: true

class ServiceBot::FreddyCallbackHandlers::Slack::ServiceItems::PrivateHandler
  include ServiceBot::FreddyCallbackHandlers::Slack::ServiceItems::Payload
  include ServiceBot::Message::Scope
  include ServiceBot::Message::Slack::StreamingMessageHandler

  def initialize(items:, params:)
    @items = items
    @params = params
  end

  def call
    ask_user_to_check_dm_in_channel
    post_item_suggestions_to_dm
  end

  private

  def ask_user_to_check_dm_in_channel
    return if dm_scope?
    post_check_dm_message_in_channel
    post_go_to_app_button_in_group
  end

  def post_check_dm_message_in_channel
    if Account.current.slack_group_streaming?
      post_or_update_message(ask_user_to_check_dm_payload)
    else
      ServiceBot::Actions::PostMessage.new(payload: ask_user_to_check_dm_payload).call
    end
  end

  def ask_user_to_check_dm_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: Account.current.slack_group_streaming? ? channel_context : @params[:channel_context],
      template: :simple_message,
      template_params:{ message: I18n.t('answer_bot.templates.check_dm') }
    ).channel_payload
  end

  def post_go_to_app_button_in_group
    SidekiqWorker.enqueue(ServiceBot::ExperienceHandler::PostAsyncMessageWorker, params: go_to_app_button_in_group_payload)
  end

  def go_to_app_button_in_group_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: @params[:channel_context],
      template: :slack_redirect_to_tab,
      template_params: { tab_url: ServiceBot::Slack::DeepLinkUrlHelper.tab_url('messages'), button_name: I18n.t('common.go_to_app') }
    ).channel_ephemeral_payload
  end

  def post_item_suggestions_to_dm
    if Account.current.mee_slack_streaming?
      post_or_update_message(post_item_suggestions_payload)
    else
      ServiceBot::Actions::PostMessage.new(payload: post_item_suggestions_payload).call
    end
  end

  def post_item_suggestions_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: Account.current.mee_slack_streaming? ? channel_context : @params[:channel_context],
      template: :service_item_suggestions_in_dm,
      template_params: template_params('DM').merge(template_values)
    ).dm_payload.merge(options: ServiceBot.prevent_unfurl)
  end

  def template_values
    ServiceBot::TemplateValues::ServiceItems.new(params: params).call
  end

  def params
    {
      params: @params,
      result_items: @items
    }
  end
end
