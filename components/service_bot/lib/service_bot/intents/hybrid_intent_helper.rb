# frozen_string_literal: true
class ServiceBot::Intents::HybridIntentHelper
  SUGGESTION_COUNT = 3

  def initialize(params:)
    @params = params
  end

  def result_articles
    @_result_articles ||= ServiceBot::Intents::SolutionArticles.new(article_params[:responses][0]
                                                                      .merge(feedback: false, limit: solution_articles.size)).process
  end

  def result_items
    @_result_items ||= ServiceBot::Intents::ServiceItems.new(service_item_params[:responses][0]
                                                               .merge(feedback: false, limit: service_items.size)).process
  end

  def article_params
    article_param = ParamsHelper.mark_unsafe(params: @params.dup)
    article_param[:responses][0].deep_merge!(intent_meta: {articles: solution_articles})
    article_param
  end

  def service_item_params
    service_item_param = ParamsHelper.mark_unsafe(params: @params.dup)
    service_item_param[:responses][0].deep_merge!(intent_meta: {service_items: service_items})
    service_item_param
  end

  def hybrid_results
    @_hybrid_results ||=
      hybrid.each_with_object({ solution_articles: [], service_items: [] }) do |doc, output|
        break output if output[:solution_articles].size + output[:service_items].size == SUGGESTION_COUNT
        output[doc['document_type'].to_sym].push(doc) if consolidated_result_ids[doc['document_type'].to_sym].include?(doc['id_at_source'].to_i)
      end
  end

  private

  def consolidated_result_ids
    { solution_articles: result_article_ids, service_items: result_item_ids }
  end

  def result_article_ids
    @_result_article_ids ||= result_articles.collect(&:id)
  end

  def result_item_ids
    @_result_item_ids ||= result_items.collect(&:id)
  end

  def hybrid
    @hybrid ||= @params[:responses].first.dig(:intent_meta, :hybrid)
  end

  def service_items
    @service_items ||= hybrid.select { |res| res[:document_type] == 'service_items' }
  end

  def solution_articles
    @solution_articles ||= hybrid.select { |res| res[:document_type] == 'solution_articles' }
  end
end
