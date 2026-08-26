# frozen_string_literal: true
class ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group::Default
  include ServiceBot::Message::Slack::StreamingMessageHandler
  def initialize(params:)
    @params = params
  end

  def call
    ask_user_to_check_home_tab
    post_home_tab_button_in_channel
  end

  private

  def ask_user_to_check_home_tab
    if Account.current.slack_group_streaming?
      post_or_update_message(check_home_tab_payload)
    else
      ServiceBot::Actions::PostMessage.new(payload: check_home_tab_payload).call
    end
  end

  def post_home_tab_button_in_channel
    SidekiqWorker.enqueue(ServiceBot::ExperienceHandler::PostAsyncMessageWorker, params: view_home_tab_button_payload)
  end

  def check_home_tab_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: Account.current.slack_group_streaming? ? channel_context : @params[:channel_context],
      template: :simple_message,
      template_params: { message: I18n.t('answer_bot.slack.templates.redirect_to_home_tab') }
    ).channel_payload
  end

  def view_home_tab_button_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: @params[:channel_context],
      template: :slack_redirect_to_tab,
      template_params: {
        button_name: I18n.t('common.go_to_home_tab'),
        tab_url: ServiceBot::Slack::DeepLinkUrlHelper.tab_url('home')
      }
    ).channel_ephemeral_payload
  end
end
