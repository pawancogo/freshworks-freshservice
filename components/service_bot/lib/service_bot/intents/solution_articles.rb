# frozen_string_literal: true

module ServiceBot::Intents
  class SolutionArticles < ServiceBot::Intents::Base
    def process
      send_advise_feedback_to_freddy(:articles, articles) if impacted_by_acl?
      articles
    end

    private

    def articles
      @_articles ||= Account.current.solution_articles
                                    .exclude_archived_ws
                                    .order(order)
                                    .visible_to(User.current)
                                    .where(id: article_ids)
                                    .limit(@limit)
    end

    def article_ids
      @_article_ids ||= @intent_meta[:articles]
                          .reject { |article| article[:source_type] == 'external' }
                          .collect { |article| article[:id_at_source].to_i }
    end

    def order
      Arel.sql(ActiveRecord::Base.send(:sanitize_sql_array, ['field(solution_articles.id,?)', article_ids]))
    end

    def impacted_by_acl?
      results_affected_by_acl?(freddy_item_count: article_ids.count,
                               product_item_count: articles.size,
                               suggestion_count: SUGGESTION_COUNT)
    end
  end
end
