# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
class ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Group::NoHybridResults
  include ServiceBot::FreddyCallbackHandlers::Msteams::FeedbackMetaData
  include ServiceBot::Message::Scope

  def initialize(params:, scope:)
    @params = params
    @scope = scope
  end

  def call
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
      feedback_meta: feedback(@scope),
      feedback_controls: { search_on_portal: true },
      message: I18n.t('answer_bot.templates.no_relevant_results_found_message')
    }
  end
end
