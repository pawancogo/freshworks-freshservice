# frozen_string_literal: true

class ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PublicHandler
  include ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::Payload
  include ServiceBot::Message::Slack::AutoTicketCreationMethods
  include ServiceBot::Message::Slack::StreamingMessageHandler

  def initialize(articles:, params:)
    @articles = articles
    @params = params
  end

  def call
    post_article_suggestions_in_channel
    sync_response_to_ticket(bot: true, reply: reply_text)
    generate_resolution_note
    post_feedback_controls_in_channel
  end

  private

  # post article suggestions in channel
  def post_article_suggestions_in_channel
    if Account.current.slack_group_streaming?
      post_or_update_message(article_suggestions_payload)
    else
      ServiceBot::Actions::PostMessage.new(payload: article_suggestions_payload).call
    end
  end

  def post_feedback_controls_in_channel
    SidekiqWorker.enqueue(ServiceBot::ExperienceHandler::PostAsyncMessageWorker, params: feedback_control_suggestions.channel_ephemeral_payload) if conversational_support? && Account.current.va_summarize_enabled?
  end

  def article_suggestions_payload
    article_suggestions.channel_payload.merge(options: ServiceBot.prevent_unfurl)
  end

  def public?
    true
  end

  def scope
    @params[:channel_context][:scope]
  end

  def reply_text
    formatter = ServiceBot::Services::TicketReplyFormatter.new
    if summarized_content.present?
      formatter.add_formatted_content(summarized_content)
      formatter.add_citations(suggested_articles, external_articles) if Account.current.virtual_agent_v3? && (suggested_articles.present? || external_articles.present?)
    else
      formatter.add_heading(I18n.t('answer_bot.templates.few_articles_related_to_query'))
      formatter.add_articles(suggested_articles, article_url_options) if suggested_articles.present?
    end
    formatter.to_html
  end

  def article_url_options
    {
      trace_id: @params[:trace_id] || @params.dig(:channel_context, :trace_id),
      conversation_id: @params[:conversation_id] || @params.dig(:channel_context, :conversation_id)
    }
  end

  def generate_resolution_note
    ServiceBot::ExperienceHandler::Slack::GenerateResolutionNote.new(@params).call
  end
end
