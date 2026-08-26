# frozen_string_literal: true

class Search::RelatedArticleSearch
  def initialize(search_key, limit, article_id)
    @search_key = search_key
    @size = limit
    @article_id = article_id
  end

  def call
    Search::V2::QueryHandler.new({
      account_id:   Account.current.id,
      context:      :portal_related_articles,
      exact_match:  Search::Utils.exact_match?(@search_key),
      es_models:    { 'article' => { model: 'Solution::Article', associations: []}},
      current_page: Search::Utils::DEFAULT_PAGE,
      offset:       0,
      types:        ['article'],
      es_params:    ({
        account_id: Account.current.id,
        request_id: message_uuid,
        search_term: @search_key,
        article_id: @article_id,
        size: @size,
        from: Search::Utils::DEFAULT_OFFSET,
        freshquery: Search::ArticleQueryBuilder.new.related_articles
      })
    }).query_results
  end

  private

  def message_uuid
    Thread.current[:message_uuid].is_a?(Array) ? Thread.current[:message_uuid].try(:first) : Thread.current[:message_uuid]
  end
end
