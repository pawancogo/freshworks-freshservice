# frozen_string_literal: true
class ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent
  include ServiceBot::Message::Scope
  include ServiceBot::FreddyCallbackHandlers::Unknown::CommonMethods
  HANDLER = {
    v2_unknown: ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler,
    v1_unknown: ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V1UnknownIntentHandler,
    lower_plan: ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::LowerPlanHandler
  }.with_indifferent_access

  def initialize(params:)
    @params = params
  end

  def call
    return if drop_message?
    HANDLER[type].new(params: @params).call
  end

  private

  def type
    Account.current.virtual_agent_with_esm? ? va_unknown_intent : :lower_plan
  end

  def v2_account?
    ServiceBot::Msteams::CurrentTenant.new(tenant_id: @params.dig(:channel_context, :channel_unique_id)).msteams_v2_account?
  end

  def va_unknown_intent
    v2_account? ? :v2_unknown : :v1_unknown
  end

  def event
    @params.dig(:channel_context, :event_type)
  end

  def follow_up_required?
    status.eql?('FOLLOWUP_FOR_INTENT_DETECTION')
  end

  def parent_thread?
    @params.dig(:channel_context, :channel_thread_id).eql?(@params.dig(:channel_context, :channel_message_id))
  end

  def drop_message?
    case
    when status.in?(%w[QUERY_BY_OTHER_USER NO_CONVERSATION_FOUND DEACTIVATED_CONVERSATION])
      true
    when group_scope? && va_summarization_enabled_for_bot_not_mentioned? && status.eql?('ATTACHMENT_NOT_SUPPORTED')
      true
    when group_scope? && va_summarization_enabled_for_bot_not_mentioned? && Account.current.conversational_support_in_msteams_channel?
      !follow_up_required? && parent_thread?
    else
      event.eql?('message_received') && group_scope? && parent_thread?
    end
  end

  def status
    @params[:responses].first.dig(:intent_meta, :status)
  end
end
