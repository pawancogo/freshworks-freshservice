# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
class ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::EducateUser::Dm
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
      dm_or_streaming_payload(template: :educate_user_msteams, template_params: { messages: template_values, user_name: User.current.first_name(strip: true) })
    else
      ServiceBot::Actions::MessagePayloadFactory.new(
        context: @params[:channel_context],
        template: :educate_user_msteams,
        template_params: {messages: template_values, user_name: User.current.first_name(strip: true)}
      ).teams_dm_payload
    end
  end

  def template_values
    [
      :greeting_message ,
      :suggestions_message
    ]
  end
end
