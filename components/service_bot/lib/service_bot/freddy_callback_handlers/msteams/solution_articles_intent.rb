# frozen_string_literal: true
class ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticlesIntent
  include ServiceBot::Message::Scope
  HANDLER = {
    v1_private: ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::V1PrivateHandler,
    v2_private: ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::V2PrivateHandler,
    public: ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::PublicHandler
  }

  def initialize(params:)
    @params = params
  end

  def call
    if summarization_status.present?
      summarization_status.in?(ServiceBot::FREDDY_GENAI_SA_STATUSES) ? post_message_to_handler : post_cant_find_anything
    else
      (solution_articles.present? || summarized_content.present?) ? post_message_to_handler : post_cant_find_anything
    end
  end

  private

  def solution_articles
    @_solution_articles ||= ServiceBot::Intents::SolutionArticles.new(freddy_response.merge(limit: size, conversation_id: @params[:conversation_id], message_id: @params[:message_id])).process
  end

  def summarized_content
    @params[:responses].first.dig(:intent_meta, :summarized_content)
  end

  def freddy_response
    @_freddy_response ||= @params[:responses][0]
  end

  def size
    freddy_response[:intent_meta][:articles].size
  end

  def post_message_to_handler
    HANDLER[type].new(params: @params, articles: solution_articles).call
  end

  def post_cant_find_anything
    ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent.new(params: @params).call
  end

  def type
    private? ? private_type : :public
  end

  def private?
    dm_scope? || private_article_present? || external_article_present?
  end

  def private_type
    v2_account? ? :v2_private : :v1_private
  end

  def private_article_present?
    solution_articles.joins(:folder).where('solution_folders.visibility > 2').exists?
  end

  def v2_account?
    Account.current.msteams_v2_account?
  end

  def summarization_status
    @params[:responses].first.dig(:intent_meta, :status)
  end

  def external_article_present?
    @params[:responses].first.dig(:intent_meta, :articles).any? { |article| article[:source_type] == 'external' }
  end
end
