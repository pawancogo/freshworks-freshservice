# frozen_string_literal: true
class ServiceBot::FreddyCallbackHandlers::Slack::Hybrid::PublicHandler
  include ServiceBot::Message::Slack::AutoTicketCreationMethods
  include ServiceBot::Message::Slack::StreamingMessageHandler
  def initialize(params:, articles:, items:, hybrid_results:)
    @params = params
    @result_articles = articles
    @result_items = items
    @hybrid_results = hybrid_results
  end

  def call
    post_suggestions_in_channel
    sync_response_to_ticket(bot: true, reply: reply_text)
    post_feedback_controls_in_channel
  end

  private

  def post_suggestions_in_channel
    if Account.current.slack_group_streaming?
      post_or_update_message(hybrid_suggestions_payload)
    else
      ServiceBot::Actions::PostMessage.new(payload: hybrid_suggestions_payload).call
    end
  end

  def post_feedback_controls_in_channel
    SidekiqWorker.enqueue(ServiceBot::ExperienceHandler::PostAsyncMessageWorker, params: feedback_controls_payload)
  end

  def hybrid_suggestions_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: Account.current.slack_group_streaming? ? channel_context : @params[:channel_context],
      template: :channel_hybrid_response_list,
      template_params: hybrid_suggestions).channel_payload.merge(options: ServiceBot.prevent_unfurl)
  end

  def hybrid_suggestions
    @_hybrid_suggestions ||= ServiceBot::FreddyCallbackHandlers::Slack::Hybrid::Payload.new(template_params: template_params).call
  end

  def template_params
    {
      params: @params,
      result_articles: @result_articles,
      result_items: @result_items,
      hybrid_results: @hybrid_results,
      scope: 'GROUP'
    }
  end

  def feedback_controls_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: @params[:channel_context],
      template: :channel_feedback_controls,
      template_params: hybrid_suggestions).channel_ephemeral_payload
  end

  def reply_text
    formatter = ServiceBot::Services::TicketReplyFormatter.new
    formatter.add_heading(I18n.t('answer_bot.templates.few_results_related_to_query'))

    if @result_articles.present?
      display_articles = @result_articles[0, @hybrid_results[:solution_articles]&.size || 3]
      formatter.add_articles(display_articles)
    end

    if @result_items.present?
      display_items = @result_items[0, @hybrid_results[:service_items]&.size || 3]
      formatter.add_service_items(display_items, trace_id: trace_id)
    end

    formatter.to_html
  end

  def trace_id
    @params[:trace_id] || @params.dig(:channel_context, :trace_id)
  end
end
