# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Slack::SolutionSuggestionsFeedback::DmScope::No
  include ServiceBot::ExperienceHandler::Slack::ChannelContext
  include ServiceBot::EventHandlers::Concerns::ChatAiAgentChannelConcern

  def initialize(params:)
    @params = params.with_indifferent_access
    Helpdesk::Utils::LocaleMethods.set_locale
  end

  def call
    if chat_ai_agent_deployed_in_account_level?
      delete_feedback_buttons
    else
      conv_summary_from_freddy
      update_with_raise_a_ticket_button
    end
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

  def update_with_raise_a_ticket_button
    ServiceBot::Actions::SlackHooks.new(payload: payload).call
  end

  def payload
    ServiceBot::Actions::HooksPayloadFactory.new(
      params: @params,
      template: :simple_message_with_button,
      template_params: template_params
    ).update_payload
  end

  def template_params
    {
      message: I18n.t('answer_bot.templates.not_helpful_feedback'),
      action_id: "FS_SERVICE_BOT_RAISE_A_TICKET_IN_DM",
      button_name: I18n.t('answer_bot.templates.raise_a_ticket'),
      trace_id: preserved_context['trace_id'],
      conversation_id: preserved_context['conversation_id'],
      query_text: preserved_context['query_text'],
      show_button: true,
      show_divider: true,
      group_id: preserved_context['group_id'],
      parent_thread_id: preserved_context['parent_thread_id'],
      channel_unique_id: preserved_context['channel_unique_id']
    }
  end

  def conv_summary_from_freddy
    ServiceBot::Freddy::ConvSummary.new( params: @params.merge(conversation_id: preserved_context['conversation_id']) ).call
  end
end
