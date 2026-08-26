# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
class ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::EducateUser::Group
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
      template: :educate_user_msteams,
      template_params: { messages: template_values, user_name: User.current.first_name(strip: true) }
    ).teams_channel_payload
  end

  def template_values
    User.current.privilege?(:manage_account) ? admin_messages : agent_messages
  end

  def admin_messages
    [
      :greeting_message_group,
      :mention_bot_message,
      :my_ticket_message,
      :fetch_ticket_message,
      :associate_message,
      :dissociate_message,
      :reassociate_message,
      :help_message
    ]
  end

  def agent_messages
    [
      :greeting_message_group,
      :mention_bot_message,
      :my_ticket_message,
      :fetch_ticket_message,
      :help_message
    ]
  end
end
