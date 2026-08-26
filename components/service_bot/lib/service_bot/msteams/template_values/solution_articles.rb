# frozen_string_literal: true
class ServiceBot::Msteams::TemplateValues::SolutionArticles
  include ServiceBot::Helpers::TranslationsHelper
  include ServiceBot::FreddyCallbackHandlers::Msteams::FeedbackMetaData
  SUGGESTION_COUNT = 3
  TRANSLATION_TEXT = %i(read_full_article few_articles_related_to_query search_service_items above_doesnt_help_you_can_try raise_a_ticket search_for_service_items search_solution_article raise_a_ticket place_request search_for_solution_article more_solution_articles  more_service_items show_more_solution_articles show_more_service_items search_on_portal)

  def initialize(params:)
    @params = params[:params]
    @result_articles = params[:result_articles]
    @scope = params[:scope]
  end

  def call
    values
  end

  private

  def values
    Solution::ArticleBlueprint.render_as_hash(articles_to_display, view: :channel_view, root: :solution_articles)
                              .merge(feedback_meta: feedback(@scope, feedback_property: 'solutions'))
                              .merge(translations(TRANSLATION_TEXT, { query_text: query_text }))
                              .merge(template_values)

  end

  def articles_to_display
    @result_articles.first(SUGGESTION_COUNT)
  end

  def template_values
    ServiceBot::TemplateValues::SolutionArticles.new(params: template_params).call
  end

  def template_params
    {
      params: @params,
      result_articles: @result_articles
    }
  end

  def query_text
    @params[:query_text]
  end
end
