# frozen_string_literal: true
class ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::Default
  include ServiceBot::FreddyCallbackHandlers::Msteams::FeedbackMetaData
  include ServiceBot::FreddyCallbackHandlers::PolicyViolation
  def initialize(params:, scope:)
    @params = params
    @scope = scope
  end

  def call
    return post_policy_violation_message if responsible_ai_policy_violation?
    post_default_unknown_card
    conv_summary_from_freddy if raise_a_ticket_message?
  end

  private

  def post_default_unknown_card
    ServiceBot::Actions::V1::PostMessage.new(payload: default_unknown_card_payload).call
  end

  def post_policy_violation_message
    ServiceBot::Actions::V1::PostMessage.new(payload: v1_policy_violation_payload).call
  end

  def default_unknown_card_payload
    ServiceBot::Message::PayloadFactory.new(template: template, values: values, to: ServiceBot.email_from_params(@params), params: @params).call
  end

  def values
    {
      show_button: !follow_up_required? && !attachment_processing_issue? && !attachment_found?,
      feedback_meta: feedback(@scope),
      raise_a_ticket: I18n.t('answer_bot.templates.raise_a_ticket'),
      message: message
    }
  end

  def message
    case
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

  def template
    Account.current.va_summarize_enabled? ? :simple_message_text : :default_card
  end

  def attachment_found?
    status.eql?('ATTACHMENT_NOT_SUPPORTED')
  end

  def raise_a_ticket_message?
    [I18n.t('answer_bot.templates.raise_a_ticket_message'), I18n.t('answer_bot.default_text')].include?(values[:message])
  end
end
