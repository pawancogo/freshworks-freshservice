# frozen_string_literal: true

class ServiceBot::TemplateValues::Hybrid
  def initialize(template_params:)
    @params = template_params[:params]
    @result_articles = template_params[:result_articles]
    @result_items = template_params[:result_items]
    @hybrid_results = template_params[:hybrid_results]
  end

  def call
    values
  end

  private

  def values
    {
      feedback_controls: feedback_controls,
      excluded_article_ids: excluded_article_ids,
      excluded_item_ids: excluded_item_ids,
      service_items_count: items_to_display.size,
      solution_articles_count: articles_to_display.size
    }
  end

  def feedback_controls
    {
      more_solution_articles: more_solution_articles?,
      more_service_items: more_service_items?,
      search_on_portal: search_on_portal?,
      ask_feedback: true
    }
  end

  def articles_to_display
    @_articles_to_display ||= @result_articles[0, @hybrid_results[:solution_articles].size]
  end

  def items_to_display
    @_items_to_display ||= @result_items[0, @hybrid_results[:service_items].size]
  end

  def more_solution_articles?
    articles_to_display.size < @result_articles.size
  end

  def more_service_items?
    items_to_display.size < @result_items.size
  end

  def search_on_portal?
    !(more_solution_articles? && more_service_items?)
  end

  def excluded_article_ids
    consolidated_ids_from_freddy[:solution_articles] - result_article_ids + articles_to_display.collect(&:id)
  end

  def excluded_item_ids
    consolidated_ids_from_freddy[:service_items] - result_item_ids + items_to_display.collect(&:id)
  end

  def consolidated_ids_from_freddy
    @_consolidated_ids_from_freddy ||= freddy_hybrid_response.each_with_object({ solution_articles: [], service_items: [] }) { |doc, output| output[doc[:document_type].to_sym].push(doc['id_at_source'].to_i) }
  end

  def freddy_hybrid_response
    @params[:responses][0].dig(:intent_meta, :hybrid)
  end

  def result_article_ids
    @result_articles.collect(&:id)
  end

  def result_item_ids
    @result_items.collect(&:id)
  end
end
