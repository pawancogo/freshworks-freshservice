# frozen_string_literal: true

module Solution
  class Article
    class FullTextSearch
      SEARCH_CONTEXT = 'full_text_search'

      def initialize(params:)
        @params = params
        @account = Account.current
        @user = User.current
      end

      def call
        searched_articles
      end

      def freshquery
        filter_clauses.join(' AND ')
      end

      def meta
        { count: total_entries, page: page, per_page: per_page, managed_by: managed_by_article_ids }
      end

      private

      def searched_articles
        @_searched_articles ||= query_handler.query_results
      end

      def total_entries
        query_handler.total_entries
      end

      def query_handler
        @query_handler ||= ::Search::V2::QueryHandler.new(
          account_id: @account.id,
          context: SEARCH_CONTEXT,
          es_models: { 'article' => { model: 'Solution::Article', associations: ::Solution::Article::ARTICLE_INCLUDES } },
          current_page: page,
          offset: offset,
          types: ['article'],
          es_params: es_params
        )
      end

      def es_params
        {
          search_term: @params[:search_term].to_s,
          account_id: @account.id,
          request_id: Thread.current[:message_uuid],
          size: per_page,
          offset: offset,
          from: offset,
          freshquery: freshquery,
          sort_by: @params[:sort_by],
          sort_direction: @params[:dir] || 'desc'
        }
      end

      def managed_by_article_ids
        agent = @user.agent
        if agent.all_solutions_permission(:publish_solution) || agent.all_solutions_permission(:delete_solution)
          searched_articles.map(&:id)
        else
          can_manage_folder_ids = ::Solution::Folder.all_managing_folders(@account).ids
          searched_articles.each_with_object([]) do |article, output|
            output.push(article.id) if can_manage_folder_ids.include?(article.folder_id)
          end
        end
      end

      def offset
        per_page * (page - 1)
      end

      def page
        ( @params[:page].to_i < 1 ) ? 1 : @params[:page].to_i
      end

      def per_page
        max = ApiSearchConstants::MAX_ITEMS_PER_PAGE
        @params[:per_page].to_i.between?(1, max) ? @params[:per_page].to_i : max
      end

      def filter_clauses
        [
          search_term_query,
          folder_id_query,
          category_id_query,
          status_condition,
          review_status_condition,
          outdated_condition,
          language_query_str,
          deleted_query
        ].compact
      end

      def status_condition
        return nil if @params[:status].blank?
        "status:#{@params[:status]}"
      end

      def review_status_condition
        return nil if @params[:review_status].blank?
        today = Time.zone.now.utc.iso8601
        case @params[:review_status]
        when 'within'
          "review_date:>'#{today}'"
        when 'past'
          "review_date:<'#{today}'"
        end
      end

      def outdated_condition
        'outdated:true' if @params[:outdated].eql?(1)
      end

      def language_query_str
        if @params[:filter].eql? 'untranslated'
          ::Solution::Language.freshquery
        else
          ::Solution::Language.freshquery(::Solution::Language.current_language)
        end
      end

      def deleted_query
        'deleted:false'
      end

      def search_term_query
        return nil if @params[:search_term].blank?
        "~title,desc_un_html,tag_names:'#{fql_escaped_search_term}'"
      end

      def fql_escaped_search_term
        @fql_escaped_search_term ||= @params[:search_term].to_s.gsub("'", "\\\\'")
      end

      # When folder_id is passed, restrict to that folder if the user can access it.
      # Otherwise restrict to all folders visible to (or manageable by) the user.
      def folder_id_query
        Search::Fql::FolderQuery.new(key: :folder_id, values: folder_ids).build_freshquery
      end

      def folder_ids
        condition = { id: @params[:folder_id] }.compact
        @accessible_folder_ids ||= @account.folders.all_visible_and_managing_folders(@account).where(condition).ids
      end

      def category_id_query
        return nil if @params[:category_id].blank?
        "( folder_category_id:#{@params[:category_id]} )"
      end
    end
  end
end
