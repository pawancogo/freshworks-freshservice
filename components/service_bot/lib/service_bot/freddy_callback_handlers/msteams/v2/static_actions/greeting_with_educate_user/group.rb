# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
class ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::GreetingWithEducateUser::Group
  def initialize(params:)
    @params = params
  end

  def call
    post_static_actions_response_to_channels
  end

  private

  def post_static_actions_response_to_channels
    ServiceBot::Actions::PostMessage.new(payload: payload).call
  end

  def payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: @params[:channel_context],
      template: :text_message,
      template_params:  { message: I18n.t('answer_bot.greeting_with_educate_user') }
    ).teams_channel_payload
  end
end
