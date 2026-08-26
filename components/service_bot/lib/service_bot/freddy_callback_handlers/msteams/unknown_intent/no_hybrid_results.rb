# frozen_string_literal: true
class ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::NoHybridResults
  include ServiceBot::FreddyCallbackHandlers::Msteams::FeedbackMetaData

  def initialize(params:, scope:)
    @params = params
    @scope = scope
  end

  def call
    post_response_not_found_in_channel
  end

  private

  def post_response_not_found_in_channel
    ServiceBot::Actions::V1::PostMessage.new(payload: post_results_not_found_payload).call
  end

  def post_results_not_found_payload
    ServiceBot::Message::PayloadFactory.new(template: :no_hybrid_results_found, values: values, to: ServiceBot.email_from_params(@params), params: @params).call
  end

  def values
    {
      feedback_meta: feedback(@scope),
      no_result: I18n.t('answer_bot.templates.no_relevant_results_found_message'),
      raise_a_ticket: I18n.t('answer_bot.templates.raise_a_ticket'),
      search_more_on_portal: I18n.t('answer_bot.templates.search_on_portal')
    }
  end
end
