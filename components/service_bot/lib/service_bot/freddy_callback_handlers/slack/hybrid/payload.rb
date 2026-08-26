# frozen_string_literal: true
class ServiceBot::FreddyCallbackHandlers::Slack::Hybrid::Payload
  include ServiceBot::FreddyCallbackHandlers::Slack::Common

  def initialize(template_params:)
    @params = template_params[:params]
    @result_articles = template_params[:result_articles]
    @result_items = template_params[:result_items]
    @hybrid_results = template_params[:hybrid_results]
    @scope = template_params[:scope]
  end

  def call
    hybrid_suggestions
  end

  private

  def hybrid_suggestions
    {
      articles: articles_to_display,
      items: items_to_display[:items],
    }.merge(template_values).merge(template_common_values(@scope))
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
    Catalog::ItemBlueprint.render_as_hash(suggested_items, view: :va_slack_suggested_items_view, root: :items)
  end

  def suggested_items
    @result_items[0, @hybrid_results[:service_items].size]
  end
end
