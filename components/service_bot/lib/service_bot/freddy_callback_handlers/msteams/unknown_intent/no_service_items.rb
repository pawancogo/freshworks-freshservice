# frozen_string_literal: true
class ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::NoServiceItems
  include ServiceBot::FreddyCallbackHandlers::Msteams::FeedbackMetaData

  def initialize(params:, scope:)
    @params = params
    @scope = scope
  end

  def call
    conv_summary_from_freddy
    post_response_not_found_in_channel
  end

  private

  def post_response_not_found_in_channel
    ServiceBot::Actions::V1::PostMessage.new(payload: post_results_not_found_payload).call
  end

  def post_results_not_found_payload
    ServiceBot::Message::PayloadFactory.new(template: template, values: values, to: ServiceBot.email_from_params(@params), params: @params).call
  end

  def values
    {
      feedback_meta: feedback(@scope, feedback_property: 'catalog_items'),
      no_result: I18n.t('answer_bot.templates.no_relevant_results_found_message'),
      search_solution_article: I18n.t('answer_bot.templates.search_solution_article'),
      raise_a_ticket: I18n.t('answer_bot.templates.raise_a_ticket'),
      search_for_solution_article: I18n.t('answer_bot.templates.search_for_solution_article', query_text: query_text),
      search_more_on_portal: I18n.t('answer_bot.templates.search_on_portal'),
      level_one: level_one?,
      show_button: true,
      message:  I18n.t('answer_bot.templates.si_intent_unknown_message')
    }
  end

  def template
    Account.current.va_summarize_enabled? ? :simple_message_text : :no_service_item_found
  end

  def level_one?
    return @_level_one if defined?(@_level_one)
    @_level_one ||= @params[:channel_context][:intent_preferences][:solution_articles_enabled]
  end

  def query_text
    @params[:parent_query_text] || @params[:query_text]
  end
end
