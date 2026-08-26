# frozen_string_literal: true
class ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::Default
  include ServiceBot::FreddyCallbackHandlers::Slack::Common
  include ServiceBot::FreddyCallbackHandlers::PolicyViolation
  include ServiceBot::FreddyCallbackHandlers::Slack::FeedbackButtonHelper
  include ServiceBot::Message::Slack::StreamingMessageHandler
  def initialize(params:)
    @params = params
  end

  def call
    return post_policy_violation_message if responsible_ai_policy_violation?
    post_default_unknown_card
    conv_summary_from_freddy if raise_a_ticket_message?
  end

  private

  def post_default_unknown_card
    if Account.current.mee_slack_streaming?
      post_or_update_message(default_unknown_card_payload)
    else
      ServiceBot::Actions::PostMessage.new(payload: default_unknown_card_payload).call
    end
  end

  def post_policy_violation_message
    if Account.current.mee_slack_streaming?
      post_or_update_message(policy_violation_payload.dm_payload)
    else
      ServiceBot::Actions::PostMessage.new(payload: policy_violation_payload.dm_payload).call
    end
  end

  def default_unknown_card_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: Account.current.mee_slack_streaming? ? channel_context : @params[:channel_context],
      template: :cant_find_anything_template,
      template_params: template_common_values('DM').merge(feedback_controls: feedback_controls, message: message, follow_up_required: follow_up_required?)
    ).dm_payload
  end

  def message
    case
    when @params[:message].present?
      @params[:message]
    when follow_up_required?
      @params[:responses].first[:message_text]
    when attachment_found?
      I18n.t('answer_bot.templates.attachment_found_error_message')
    when attachment_processing_issue?
      I18n.t(ServiceBot::MESSAGE_TRANSLATIONS[status])
    when Account.current.va_summarize_enabled?
      Account.current.mee_agent_live_handover? ? I18n.t('answer_bot.templates.raise_ticket_or_live_agent') : I18n.t('answer_bot.templates.raise_a_ticket_message')
    else
      I18n.t('integrations.slack_template.cant_find_anything')
    end
  end

  def feedback_controls
    {
      hide_raise_a_ticket: follow_up_required? || @params[:hide_feedback_buttons] || attachment_found? || attachment_processing_issue?,
      agent_live_handover: Account.current.mee_agent_live_handover?
    }
  end

  def attachment_processing_issue?
    Account.current.mee_multi_modal_support? && ServiceBot::MESSAGE_TRANSLATIONS.key?(status)
  end

  def status
    @_status ||= @params[:responses].first.dig(:intent_meta, :status)
  end

  def follow_up_required?
    status.eql?('FOLLOWUP_FOR_INTENT_DETECTION')
  end

  def attachment_found?
    status.eql?('ATTACHMENT_NOT_SUPPORTED')
  end

  def raise_a_ticket_message?
    [I18n.t('answer_bot.templates.raise_a_ticket_message'), I18n.t('answer_bot.templates.raise_ticket_or_live_agent'), I18n.t('integrations.slack_template.cant_find_anything')].include?(message)
  end
end
