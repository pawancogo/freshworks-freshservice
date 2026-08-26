# frozen_string_literal: true

class ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group
  include ServiceBot::FreddyCallbackHandlers::Unknown::CommonMethods
  include ServiceBot::FreddyCallbackHandlers::Unknown::AgentHandoverHandler
  UNKNOWN_INTENT_HANDLER = {
    service_items: ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::NoServiceItems,
    solution_articles: ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::NoSolutionArticles,
    hybrid: ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::NoHybridResults
  }.with_indifferent_access
  UNKNOWN_INTENT_HANDLER.default = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::Default

  def initialize(params:)
    @params = params
  end

  def call
    return if should_drop_message?
    return if handle_agent_handover('channel', @params)
    Account.current.virtual_agent_with_esm? ? post_message_to_handler : post_lower_plan_error
  end

  private

  def should_drop_message?
    if Account.current.mee_va_unknown_message_drop_enabled?
      drop_message?
    else
      drop_message? && !va_auto_incident_creation_enabled?
    end
  end

  def post_lower_plan_error
    ServiceBot::Actions::PostMessage.new(payload: lower_plan_error_payload).call
  end

  def lower_plan_error_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context:  @params[:channel_context],
      template: :lower_plan_error
    ).channel_payload
  end

  def post_message_to_handler
    UNKNOWN_INTENT_HANDLER[intent_type].new(params: @params).call
  end

  def event
    @params[:channel_context][:event_type]
  end

  def drop_message?
    return false if Account.current.mee_slack_group_streaming?
    case
    when status.in?(%w[QUERY_BY_OTHER_USER NO_CONVERSATION_FOUND DEACTIVATED_CONVERSATION])
      true
    when va_summarization_enabled_for_bot_not_mentioned?
      if status.eql?('ATTACHMENT_NOT_SUPPORTED')
        true
      elsif Account.current.multiturn_support_in_slack_channel?
        !follow_up_required? && level_one?
      end
    else
      level_one? && event.eql?('message_received')
    end
  end

  def follow_up_required?
    status.eql?('FOLLOWUP_FOR_INTENT_DETECTION')
  end

  def status
    @params[:responses].first.dig(:intent_meta, :status)
  end

  def level_one?
    @params.dig(:channel_context, :channel_thread_id).eql?(@params.dig(:channel_context, :channel_message_id))
  end
end
