# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Slack::SolutionSuggestionsFeedback::DmScope::Yes
  include ServiceBot::ExperienceHandler::Slack::ModalStateHelper
  include ServiceBot::EventHandlers::Concerns::ChatAiAgentChannelConcern
  def initialize(params:)
    @params = params.with_indifferent_access
    Helpdesk::Utils::LocaleMethods.set_locale
  end

  def call
    post_user_marked_this_helpful_in_channel
    add_emoji_to_thread
    post_emoji_in_channel_thread if should_post_emoji_in_channel_thread?
    update_with_user_marked_this_helpful_message
    delete_feedback_buttons
  end

  private

  def add_emoji_to_thread
    ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper.new(params: @params, emoji_name: 'thumbsup').call
  end

  def should_post_emoji_in_channel_thread?
    context_switch? && preserved_context['ext_channel_id'].present?
  end

  def post_emoji_in_channel_thread
    ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper.new(params: emoji_payload, emoji_name: 'thumbsup').call
  end

  def emoji_payload
    {
      "slack_channel_id": preserved_context['ext_channel_id'],
      "parent_thread_id": preserved_context['parent_thread_id'],
      "workspace_id": @params.dig('client', 'channel_unique_id')
    }
  end

  def post_user_marked_this_helpful_in_channel
    return if chat_ai_agent_deployed_in_account_level?
    ServiceBot::Actions::PostMessage.new(payload: feedback_payload).call if context_switch?
  end

  def update_with_user_marked_this_helpful_message
    return if chat_ai_agent_deployed_in_account_level?
    ServiceBot::Actions::SlackHooks.new(payload: payload).call
  end

  def delete_feedback_buttons
    return unless chat_ai_agent_deployed_in_account_level?
    ServiceBot::Actions::SlackHooks.new(payload: delete_buttons_payload).call
  end

  def delete_buttons_payload
    ServiceBot::Actions::HooksPayloadFactory.new(
      params: @params,
    ).delete_payload
  end

  def payload
    ServiceBot::Actions::HooksPayloadFactory.new(
      params: @params,
      template: :simple_message_with_button,
      template_params: { message: I18n.t('answer_bot.templates.thanks_for_feedback_msg'), show_divider: true }
    ).update_payload
  end

  def feedback_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: channel_context,
      template: :simple_message_with_button,
      template_params: { message: I18n.t('answer_bot.templates.thanks_for_feedback_msg') }
    ).channel_payload
  end

  def channel_context
    {
      channel_type: 'slack',
      channel_thread_id: preserved_context['parent_thread_id'],
      realm_workspace_id: @params.dig(:client, :channel_unique_id),
      group_id: preserved_context['group_id']
    }
  end

  def context_switch?
    preserved_context['parent_thread_id'].present?
  end
end
