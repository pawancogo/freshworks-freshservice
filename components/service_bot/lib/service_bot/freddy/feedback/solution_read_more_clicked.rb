# frozen_string_literal: true

class ServiceBot::Freddy::Feedback::SolutionReadMoreClicked
  include ServiceBot::Freddy::Feedback::DefaultPayload
  def initialize(params:, trace_id:)
    @params = params
    @account = Account.current
    @trace_id = trace_id
    @article_id_at_source = params[:id]
  end

  def call
    SidekiqWorker.enqueue(ServiceBot::FreddyFeedbackWorker, feedback_data: payload)
  end

  private

  def payload
    default_payload.merge(
      feedback_type: 'article_suggest',
      event_type: 'click_read_more::snippet',
      is_helpful: true,
      article_id_at_source: @article_id_at_source.to_s
    )
  end
end
