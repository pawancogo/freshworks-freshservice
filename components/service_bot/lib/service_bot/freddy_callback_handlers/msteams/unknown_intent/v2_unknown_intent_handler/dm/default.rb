# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
class ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Dm::Default
  include ServiceBot::FreddyCallbackHandlers::Msteams::FeedbackMetaData
  include ServiceBot::Message::Scope
  include ServiceBot::FreddyCallbackHandlers::PolicyViolation
  include ServiceBot::FreddyCallbackHandlers::Msteams::FeedbackButtonHelper
  include ServiceBot::Message::PayloadTypeResolver
  def initialize(params:, scope:)
    @params = params
    @scope = scope
  end

  def call
    return post_policy_violation_message if responsible_ai_policy_violation?
    post_cant_find_anything
    conv_summary_from_freddy if raise_a_ticket_message?
  end

  private

  def post_cant_find_anything
    ServiceBot::Actions::PostMessage.new(payload: results_not_found_dm_payload).call
  end

  def post_policy_violation_message
    ServiceBot::Actions::PostMessage.new(payload: msteams_policy_violation_payload).call
  end

  def msteams_policy_violation_payload
    if Account.current.mee_msteams_streaming?
      dm_or_streaming_payload(template: :simple_message_msteams, template_params: { message: policy_violation_message, weight: 'Default' })
    else
      ServiceBot::Actions::MessagePayloadFactory.new(
        context: @params[:channel_context],
        template: :simple_message_msteams,
        template_params: { message: policy_violation_message, weight: 'Default' }
      ).teams_dm_payload
    end
  end

  def results_not_found_dm_payload
    if Account.current.mee_msteams_streaming?
      dm_or_streaming_payload(template: :cant_find_anything_msteams, template_params: values)
    else
      ServiceBot::Actions::MessagePayloadFactory.new(
        context: @params[:channel_context],
        template: :cant_find_anything_msteams,
        template_params: values
      ).teams_dm_payload
    end
  end

  def values
    {
      feedback_meta: feedback(@scope),
      feedback_controls: { hide_raise_a_ticket: hide_feedback_buttons? },
      message: message,
      show_ai_disclaimer: show_ai_disclaimer?
    }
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
      I18n.t('answer_bot.templates.raise_a_ticket_message')
    else
      I18n.t('answer_bot.default_text')
    end
  end

  def follow_up_required?
    status.eql?('FOLLOWUP_FOR_INTENT_DETECTION')
  end

  def attachment_processing_issue?
    Account.current.mee_multi_modal_support? && ServiceBot::MESSAGE_TRANSLATIONS.key?(status)
  end

  def hide_feedback_buttons?
    follow_up_required? || @params[:hide_feedback_buttons].present? || attachment_processing_issue? || attachment_found?
  end

  def msteams_conversational_support?
    Account.current.va_summarize_enabled? && Account.current.conversational_support_in_msteams_channel?
  end

  def attachment_found?
    status.eql?('ATTACHMENT_NOT_SUPPORTED')
  end

  def show_ai_disclaimer?
    msteams_conversational_support? && (follow_up_required? || @params[:message].present?)
  end

  def raise_a_ticket_message?
    [I18n.t('answer_bot.templates.raise_a_ticket_message'), I18n.t('answer_bot.default_text')].include?(values[:message])
  end
end
