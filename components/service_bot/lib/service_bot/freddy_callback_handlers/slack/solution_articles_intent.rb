# frozen_string_literal: true

class ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticlesIntent
  include ServiceBot::Message::Scope
  HANDLER = {
    private: ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler,
    public: ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PublicHandler,
    cant_find_anything: ServiceBot::FreddyCallbackHandlers::Slack::UnknownIntent
  }

  def initialize(params:)
    @params = params
  end

  def call
    if multiturn_support_in_slack_channel? && summarization_status.present?
      summarization_status.in?(ServiceBot::FREDDY_GENAI_SA_STATUSES) ? post_message_to_handler : post_cant_find_anything
    elsif conversational_support_enabled? && summarization_status.present?
      (valid_dm_summary? || valid_group_summary?) ? post_message_to_handler : post_cant_find_anything
    else
      (articles.present? || summarized_content.present?) ? post_message_to_handler : post_cant_find_anything
    end
  end

  private

  def post_message_to_handler
    HANDLER[type].new(params: @params, articles: articles).call
  end

  def articles
    @_articles ||= ServiceBot::Intents::SolutionArticles.new(freddy_response.merge(limit: articles_size, conversation_id: @params[:conversation_id], message_id: @params[:message_id])).process
  end

  def freddy_response
    @_freddy_response ||= @params[:responses][0]
  end

  def post_cant_find_anything
    HANDLER[:cant_find_anything].new(params: @params).call
  end

  def type
    return :public if Account.current.mee_channel_sa_intent_disabled? && group_scope?

    (dm_scope? || private_article_present? || external_article_present?) ? :private : :public
  end

  def private_article_present?
    articles.joins(:folder).where('solution_folders.visibility > 2').exists?
  end

  def articles_size
    freddy_response[:intent_meta][:articles].size
  end

  def summarized_content
    @params[:responses].first.dig(:intent_meta, :summarized_content)
  end

  def summarization_status
    @params[:responses].first.dig(:intent_meta, :status)
  end

  def valid_dm_summary?
    dm_scope? && summarization_status.in?(ServiceBot::FREDDY_GENAI_SA_STATUSES)
  end

  def valid_group_summary?
    group_scope? && summarization_status.eql?(ServiceBot::SUMMARIZATION_STATUS)
  end

  def conversational_support_enabled?
    Account.current.conversational_support_in_slack_channel? && Account.current.va_summarize_enabled?
  end

  def multiturn_support_in_slack_channel?
    Account.current.multiturn_support_in_slack_channel? && Account.current.va_summarize_enabled?
  end

  def external_article_present?
    @params[:responses].first.dig(:intent_meta, :articles).any? { |article| article[:source_type] == 'external' }
  end
end
