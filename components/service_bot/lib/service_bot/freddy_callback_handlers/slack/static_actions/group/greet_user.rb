# frozen_string_literal: true
class ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group::GreetUser
  def initialize(params:)
    @params = params
  end

  def call
    post_ask_query_message_in_channel
  end

  private

  def post_ask_query_message_in_channel
    ServiceBot::Actions::PostMessage.new(payload: payload).call
  end

  def payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: @params[:channel_context],
      template: :simple_message,
      template_params: { message: I18n.t('answer_bot.templates.type_your_query')}
    ).channel_payload
  end
end
