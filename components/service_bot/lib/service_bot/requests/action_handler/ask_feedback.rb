# frozen_string_literal: true

class ServiceBot::Requests::ActionHandler::AskFeedback
  def initialize(params:)
    @params = params
  end

  def call
    return unless valid_trace?
    sleep(1) # one sec delay so that feedback does not reach before ticket confirmation.
    ServiceBot::Actions::V1::PostMessage.new(payload: ask_feedback_payload).call
  end

  private

  def valid_trace?
    ServiceBot::Freddy::Trace.new(trace_id: @params[:trace_id]).valid?(:why_not_helpful)
  end

  def ask_feedback_payload
    ServiceBot::Message::PayloadFactory.new(template: :ask_feedback, values: ask_feedback_values, to: email_id).call
  end

  def ask_feedback_values
    {
      "title": I18n.t('answer_bot.templates.why_not_helpful'),
      "sub_title": I18n.t('answer_bot.templates.your_feedback'),
      "choices": [
        {
          "display_text": I18n.t('answer_bot.templates.irrelevant_intent'),
          "value": 'irrelevant_intent'
        },
        {
          "display_text": I18n.t('answer_bot.templates.irrelevant_responses'),
          "value": 'shown_irrelevant_responses'
        }
      ],
      "error_message": I18n.t('answer_bot.templates.please_choose'),
      "account_id": Account.current.id,
      "trace_id": @params[:trace_id],
      "label": I18n.t('answer_bot.templates.choices'),
      "submit": I18n.t('answer_bot.templates.submit')
    }
  end

  def email_id
    @params[:emailId] || @params.dig(:meta, :emailId)
  end
end
