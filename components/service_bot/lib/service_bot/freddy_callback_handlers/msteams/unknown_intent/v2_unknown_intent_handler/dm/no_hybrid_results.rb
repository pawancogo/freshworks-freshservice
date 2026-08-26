# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
class ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Dm::NoHybridResults
  include ServiceBot::FreddyCallbackHandlers::Msteams::FeedbackMetaData
  include ServiceBot::Message::Scope
  include ServiceBot::Message::PayloadTypeResolver

  def initialize(params:, scope:)
    @params = params
    @scope = scope
  end

  def call
    post_cant_find_anything
  end

  private

  def post_cant_find_anything
    ServiceBot::Actions::PostMessage.new(payload: results_not_found_dm_payload).call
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
      feedback_controls: { search_on_portal: true },
      message: I18n.t('answer_bot.templates.no_relevant_results_found_message')
    }
  end
end
