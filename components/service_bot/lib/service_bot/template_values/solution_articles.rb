# frozen_string_literal: true
class ServiceBot::TemplateValues::SolutionArticles
  include ServiceBot::TemplateValues::Common
  SUGGESTION_COUNT = 3
  def initialize(params:)
    @params = params[:params]
    @result_articles = params[:result_articles]
  end

  def call
    {
      feedback_controls: feedback_controls,
      excluded_article_ids: excluded_article_ids
    }
  end

  private

  def feedback_controls
    {
      more_solution_articles: more_solution_articles?,
      search_on_portal: search_on_portal?,
      search_service_items: search_service_items?,
      ask_feedback: ask_feedback?
    }
  end

  def excluded_article_ids
    article_ids_from_freddy - result_article_ids + articles_to_display_ids
  end

  def freddy_response
    @_freddy_response ||= @params[:responses][0]
  end

  def article_ids_from_freddy
    freddy_response[:intent_meta][:articles].collect { |article| article[:id_at_source].to_i }
  end

  def result_article_ids
    @result_articles.collect { |article| article[:id].to_i }
  end

  def articles_to_display_ids
    @result_articles[0, SUGGESTION_COUNT].collect { |article| article[:id].to_i }
  end

  def search_service_items?
    level_one? && (!hybrid_type? || summarized_content.present?)
  end

  def more_solution_articles?
    @result_articles.size > SUGGESTION_COUNT && level_one? && summarized_content.blank?
  end

  def search_on_portal?
    !level_one? || @result_articles.size <= SUGGESTION_COUNT || hybrid_type? || summarized_content.present?
  end

  def summarized_content
    @params[:responses].first.dig(:intent_meta, :summarized_content)
  end
end
