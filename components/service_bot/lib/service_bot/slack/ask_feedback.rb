# frozen_string_literal: true
class ServiceBot::Slack::AskFeedback
  include ServiceBot::ExperienceHandler::Slack::ModalStateHelper
  def initialize(params:)
    @params = params.with_indifferent_access
  end

  def call
    return unless valid_trace?
    ServiceBot::Actions::PostMessage.new(payload: ask_feedback_payload).call
  end

  private

  def ask_feedback_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: context,
      template: :ask_feedback,
      template_params: template_params
    ).dm_payload
  end

  def template_params
    {
      trace_id: trace_id,
      query_text: private_metadata['query_text'],
      conversation_id: private_metadata['conversation_id']
    }
  end

  def valid_trace?
    ServiceBot::Freddy::Trace.new(trace_id: trace_id).valid?(:why_not_helpful)
  end

  def trace_id
    private_metadata['trace_id']
  end

  def context
    { user_email: @params['user_email'], channel_type: 'slack' }
  end
end
