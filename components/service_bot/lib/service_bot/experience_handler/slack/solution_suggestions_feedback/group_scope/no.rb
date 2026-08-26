# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Slack::SolutionSuggestionsFeedback::GroupScope::No
  include ServiceBot::ExperienceHandler::Slack::ChannelContext
  include ServiceBot::EventHandlers::Concerns::ChatAiAgentChannelConcern

  def initialize(params:)
    @params = params.with_indifferent_access
  end

  def call
    conv_summary_from_freddy
    delete_feedback_buttons
    post_raise_ticket_button
  end

  private

  def delete_feedback_buttons
    ServiceBot::Actions::SlackHooks.new(payload: delete_buttons_payload).call
  end

  def delete_buttons_payload
    ServiceBot::Actions::HooksPayloadFactory.new(
      params: @params,
    ).delete_payload
  end

  def post_raise_ticket_button
    return if chat_ai_agent_deployed_in_account_level?
    ServiceBot::Actions::PostMessage.new(payload: raise_ticket_payload).call
  end

  def raise_ticket_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: channel_context,
      template: :simple_message_with_button,
      template_params: template_params
    ).channel_ephemeral_payload
  end

  def template_params
    {
      message: I18n.t('answer_bot.templates.not_helpful_feedback'),
      action_id: "FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP",
      button_name: I18n.t('answer_bot.templates.raise_a_ticket'),
      trace_id: preserved_context['trace_id'],
      conversation_id: preserved_context['conversation_id'],
      query_text: preserved_context['query_text'],
      show_button: true,
      group_id: preserved_context['group_id'],
      parent_thread_id: preserved_context['parent_thread_id'],
      channel_unique_id: preserved_context['channel_unique_id']
    }
  end

  def conv_summary_from_freddy
    return if chat_ai_agent_deployed_in_account_level?
    ServiceBot::Freddy::ConvSummary.new( params: @params.merge(conversation_id: preserved_context['conversation_id']) ).call
  end
end
