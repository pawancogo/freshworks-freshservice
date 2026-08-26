# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
class ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Group::NoServiceItems
  include ServiceBot::FreddyCallbackHandlers::Msteams::FeedbackMetaData
  include ServiceBot::Message::Scope

  def initialize(params:, scope:)
    @params = params
    @scope = scope
  end

  def call
    conv_summary_from_freddy
    post_cant_find_anything
  end

  private

  def post_cant_find_anything
    ServiceBot::Actions::PostMessage.new(payload: results_not_found_channel_payload).call
  end

  def results_not_found_channel_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: @params[:channel_context],
      template: :cant_find_anything_msteams,
      template_params: values
    ).teams_channel_payload
  end

  def values
    {
      feedback_meta: feedback(@scope, feedback_property: 'catalog_items'),
      feedback_controls: feedback_controls,
      message: message
    }
  end

  def level_one?
    return @_level_one if defined?(@_level_one)
    @_level_one ||= @params[:channel_context][:intent_preferences][:solution_articles_enabled]
  end

  def query_text
    @params[:query_text]
  end

  def feedback_controls
    msteams_conversational_support? ? {} : { search_solution_articles: level_one?, search_on_portal: true }
  end

  def message
    msteams_conversational_support? ? I18n.t('answer_bot.templates.si_intent_unknown_message') : I18n.t('answer_bot.templates.no_relevant_results_found_message')
  end

  def msteams_conversational_support?
    Account.current.va_summarize_enabled? && Account.current.conversational_support_in_msteams_channel?
  end
end
