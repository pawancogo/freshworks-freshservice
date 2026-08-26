# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Slack::SolutionSuggestionsFeedback::GroupScope::Yes
  include ServiceBot::ExperienceHandler::Slack::ChannelContext
  include ServiceBot::EventHandlers::Concerns::ChatAiAgentChannelConcern
  def initialize(params:)
    @params = params.with_indifferent_access
  end

  def call
    delete_feedback_buttons
    post_user_marked_this_helpful
  end

  private

  def delete_feedback_buttons
    ServiceBot::Actions::SlackHooks.new(payload: delete_buttons_payload).call
  end

  def delete_buttons_payload
    ServiceBot::Actions::HooksPayloadFactory.new(params: @params).delete_payload
  end

  def post_user_marked_this_helpful
    return if chat_ai_agent_deployed_in_account_level?
    ServiceBot::Actions::PostMessage.new(payload: post_user_marked_helpful_payload).call
  end

  def post_user_marked_helpful_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: channel_context,
      template: :simple_message_with_button,
      template_params: { message: I18n.t('answer_bot.templates.thanks_for_feedback_msg') }
    ).channel_payload
  end
end
