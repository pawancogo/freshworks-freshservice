# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
class ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::GreetingWithEducateUser::Dm
  include ServiceBot::Message::PayloadTypeResolver
  def initialize(params:)
    @params = params
  end

  def call
    post_static_actions_response_in_dm
  end

  private

  def post_static_actions_response_in_dm
    ServiceBot::Actions::PostMessage.new(payload: payload).call
  end

  def payload
    if Account.current.mee_msteams_streaming?
      dm_or_streaming_payload(template: :text_message, template_params: { message: I18n.t('answer_bot.greeting_with_educate_user') })
    else
      ServiceBot::Actions::MessagePayloadFactory.new(
        context: @params[:channel_context],
        template: :text_message,
        template_params:  { message: I18n.t('answer_bot.greeting_with_educate_user') }
      ).teams_dm_payload
    end
  end
end
