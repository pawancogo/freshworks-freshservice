# frozen_string_literal: true
module Solution
  module Freddy
    class ArticlesHandler
      NO_OF_ARTICLES = 3
      attr_reader :ml_response, :current_user, :workspace_id, :requester
      def initialize(ml_response:, current_user: User.current, workspace_id: nil, requester:)
        @ml_response = ml_response
        @current_user = current_user
        @workspace_id = workspace_id
        @target_lang = target_language(ml_response)
        @requester = requester
      end

      def target_language(response)
        lang = response['lang_id']
        lang = Ticket::FreddyTicketConstants::LANGUAGE_MAPPING.invert.fetch(lang, lang)
        lang
      end

      def ml_articles_by_score
        @ml_articles ||= @ml_response['articles'].sort_by { |article| article['score'] }.reverse
      end

      def acl_applied_article_ids(article_ids)
        articles = Account.current.solution_articles.where(id: article_ids, workspace_id: workspace_id)
        visible_to_current_user_ids = articles.visible_to(current_user).ids
        @acl_applied_filtered_articles[:filtered_articles][:agent] = visible_to_current_user_ids.map { |id| { id: id } }
        visible_to_requester_ids = articles.visible_to(requester).ids
        @acl_applied_filtered_articles[:filtered_articles][:requester] = visible_to_requester_ids.map { |id| { id: id } }
        (visible_to_current_user_ids & visible_to_requester_ids)
      end

      def accessible_group_ids(group_ids)
        group_ids &= User.current.accessible_groups(:manage_tickets)
        { groups: group_ids.map { |group_id| {id: group_id} } }
      end

      def permissible_articles_and_groups
        ml_article_ids_by_score = ml_articles_by_score.map { |article| article['id'].to_i }
        @acl_applied_filtered_articles = { filtered_articles: { agent: [], requester: [] } }
        if ml_article_ids_by_score.blank?
          response = article_details(ml_article_ids_by_score)
        else
          article_ids = get_top_article_ids(ml_article_ids_by_score)
          articles = article_ids.present? ? Account.current.solution_articles.where(id: article_ids) : article_ids
          response = article_details(articles)
        end
        response.merge!(@acl_applied_filtered_articles)
        group_ids = Array(@ml_response['groups']).map { |group| group['id'].to_i }
        response.merge(accessible_group_ids(group_ids))
      end

      def article_details(articles)
        Solution::ArticleBlueprint.render_as_hash(articles, view: :response_suggester, root: :articles, meta: { target_lang: @target_lang })
      end

      def get_top_article_ids(ml_article_ids_by_score)
        acl_article_ids = acl_applied_article_ids(ml_article_ids_by_score)
        (ml_article_ids_by_score & acl_article_ids)[0...NO_OF_ARTICLES]
      end
    end
  end
end
