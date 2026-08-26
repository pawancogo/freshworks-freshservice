# frozen_string_literal: true

class ServiceBot::Msteams::TemplateValues::Hybrid
  include ServiceBot::Helpers::TranslationsHelper
  include ServiceBot::FreddyCallbackHandlers::Msteams::FeedbackMetaData

  TRANSLATION_TEXT = %i(read_full_article few_results_related_to_query above_doesnt_help_you_can_try raise_a_ticket place_request more_solution_articles more_service_items search_on_portal show_more_solution_articles show_more_service_items)

  def initialize(template_params:)
    @params = template_params[:params]
    @result_articles = template_params[:result_articles]
    @result_items = template_params[:result_items]
    @hybrid_results = template_params[:hybrid_results]
    @scope = template_params[:scope]
  end

  def call
    values
  end

  private

  def values
    Solution::ArticleBlueprint.render_as_hash(articles_to_display, view: :channel_view, root: :solution_articles)
                              .merge(Catalog::ItemBlueprint.render_as_hash(items_to_display, view: :channel_view, root: :service_items))
                              .merge(feedback_meta: feedback(@scope))
                              .merge(translations(TRANSLATION_TEXT, { query_text: @params[:query_text] }))
                              .merge(template_values)
  end

  def template_values
    ServiceBot::TemplateValues::Hybrid.new(template_params: template_params).call
  end

  def template_params
    {
      params: @params,
      result_articles: @result_articles,
      result_items: @result_items,
      hybrid_results: @hybrid_results
    }
  end

  def articles_to_display
    @_articles_to_display ||= @result_articles[0, @hybrid_results[:solution_articles].size]
  end

  def items_to_display
    @_items_to_display ||= @result_items[0, @hybrid_results[:service_items].size]
  end
end
