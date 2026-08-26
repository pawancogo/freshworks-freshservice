# frozen_string_literal: true
class ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::Default
  include ServiceBot::FreddyCallbackHandlers::Slack::Common
  include ServiceBot::FreddyCallbackHandlers::PolicyViolation
  include ServiceBot::FreddyCallbackHandlers::Slack::FeedbackButtonHelper
  include ServiceBot::Message::Slack::AutoTicketCreationMethods
  include ServiceBot::Message::Slack::StreamingMessageHandler
  def initialize(params:)
    @params = params
  end

  def call
    return post_policy_violation_message if responsible_ai_policy_violation?
    generate_resolution_note
    post_cant_find_anything_in_channel
    post_raise_ticket_button_in_channel
    conv_summary_from_freddy if raise_a_ticket_message?
  end

  private

  def post_cant_find_anything_in_channel
    if Account.current.slack_group_streaming?
      post_or_update_message(cant_find_anything_payload)
    else
      ServiceBot::Actions::PostMessage.new(payload: cant_find_anything_payload).call
    end
  end

  def post_policy_violation_message
    if Account.current.slack_group_streaming?
      post_or_update_message(policy_violation_payload.channel_payload)
    else
      ServiceBot::Actions::PostMessage.new(payload: policy_violation_payload.channel_payload).call
    end
  end

  def post_raise_ticket_button_in_channel
    return if hide_feedback_buttons?
    SidekiqWorker.enqueue(ServiceBot::ExperienceHandler::PostAsyncMessageWorker, params: raise_incident_payload)
  end

  def cant_find_anything_payload
    (va_auto_incident_creation_enabled? && auto_ticket.present? && !follow_up_message?) ? auto_incident_payload : simple_message_payload
  end

  def follow_up_message?
    follow_up_required? || attachment_found? || attachment_processing_issue?
  end

  def simple_message_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: Account.current.slack_group_streaming? ? channel_context : @params[:channel_context],
      template: :simple_message,
      template_params: { message: cant_find_anything_message }
    ).channel_payload
  end

  def auto_incident_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: Account.current.slack_group_streaming? ? channel_context : @params[:channel_context],
      template: :auto_incident_creation_feedback,
      template_params: template_common_values('GROUP').merge(
        message: I18n.t('answer_bot.slack.ticket_already_created_unknown'),
        ext_channel_id: @params[:channel_context][:ext_channel_id]
      )
    ).channel_payload
  end

  def raise_incident_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: @params[:channel_context],
      template: :cant_find_anything_template,
      template_params: template_common_values('GROUP').merge(feedback_controls: feedback_controls, message: raise_ticket_message, follow_up_required: follow_up_required?)
    ).channel_ephemeral_payload
  end

  def raise_ticket_message
    chatgpt_enabled? ? " " : I18n.t('answer_bot.templates.let_human_help')
  end

  def cant_find_anything_message
    case
    when @params[:message].present?
      @params[:message]
    when follow_up_required?
      @params[:responses].first[:message_text]
    when attachment_found?
      I18n.t('answer_bot.templates.attachment_found_error_message')
    when attachment_processing_issue?
      I18n.t(ServiceBot::MESSAGE_TRANSLATIONS[status])
    when chatgpt_enabled?
      Account.current.mee_agent_live_handover? ? I18n.t('answer_bot.templates.raise_ticket_or_live_agent') : I18n.t('answer_bot.templates.raise_a_ticket_message')
    else
      I18n.t('integrations.slack_template.cant_find_anything')
    end
  end

  def feedback_controls
    {
      hide_raise_a_ticket: hide_feedback_buttons?,
      agent_live_handover: Account.current.mee_agent_live_handover?
    }
  end

  def hide_feedback_buttons?
    follow_up_required? || @params[:hide_feedback_buttons] || attachment_found? || attachment_processing_issue? || (va_auto_incident_creation_enabled? && auto_ticket.present?)
  end

  def attachment_processing_issue?
    Account.current.mee_multi_modal_support? && ServiceBot::MESSAGE_TRANSLATIONS.key?(status)
  end

  def status
    @_status ||= @params[:responses].first.dig(:intent_meta, :status)
  end

  def follow_up_required?
    status.eql?('FOLLOWUP_FOR_INTENT_DETECTION') && Account.current.multiturn_support_in_slack_channel?
  end

  def attachment_found?
    status.eql?('ATTACHMENT_NOT_SUPPORTED')
  end

  def raise_a_ticket_message?
    [I18n.t('answer_bot.templates.raise_a_ticket_message'), I18n.t('answer_bot.templates.raise_ticket_or_live_agent'), I18n.t('integrations.slack_template.cant_find_anything'), I18n.t('answer_bot.templates.let_human_help')].include?(cant_find_anything_message)
  end

  def generate_resolution_note
    ServiceBot::ExperienceHandler::Slack::GenerateResolutionNote.new(@params).call
  end
end
