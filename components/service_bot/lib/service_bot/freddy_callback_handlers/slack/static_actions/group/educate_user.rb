# frozen_string_literal: true
class ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group::EducateUser
  include ServiceBot::Message::Slack::StreamingMessageHandler
  def initialize(params:)
    @params = params
  end

  def call
    post_educate_user_message_in_channel
  end

  private

  def post_educate_user_message_in_channel
    if Account.current.slack_group_streaming?
      post_or_update_message(payload)
    else
      ServiceBot::Actions::PostMessage.new(payload: payload).call
    end
  end

  def payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: Account.current.slack_group_streaming? ? channel_context : @params[:channel_context],
      template: :simple_message,
      template_params: { message: I18n.t('answer_bot.slack.educate_user_in_channel',  user_name: User.current.name ) }
    ).channel_payload
  end
end
