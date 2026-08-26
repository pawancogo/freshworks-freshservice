# encoding: utf-8
class Support::SearchController < SupportController
  include SearchUtil

  include ActionView::Helpers::TextHelper

  def related_articles
    article = current_account.solution_articles.from_portal_workspaces.find(params[:article_id])
    @related_articles = article.related(params[:limit])
    process_translated_articles if current_account.kbase_multilingual_enabled?
    respond_to do |format|
      format.html do
        @container = params[:container]
        render layout: false
      end
      format.json do
        render json: Solution::ArticleBlueprint.render_as_json(@related_articles, view: :support)
      end
    end
  end

  private

    def process_translated_articles
      result = Solution::Article.translated_articles_with_fallback_to_primary_articles.where(id: @related_articles.map(&:id))
      @related_articles = Search::V2::PaginationWrapper.new(result, @related_articles.options.merge(total_entries: result.length))
    end

    def search_drop
      { :term => params[:term], 
        :search_results => @search_results,
        :current_filter => @current_filter,
        :pagination => @pagination,
        :v2 => false }
    end

    def render_search
      respond_to do |format|
        format.html{ 
          # Hack having a temp pagination file to handle the pagination for search
          @pagination = render_to_string :partial => 'pagination', 
              :object => main_portal? ? @items : @longest_collection

          @search = SearchDrop.new search_drop
          set_portal_page :search
          render :show
        }
        format.json{ 
          callback = "/**/#{params[:callback]}" if params[:callback]
          if (params.has_key?(:need_count) && params[:need_count].to_s == "true")
            render :json => {:count => @items.total_entries,:item => @search_results}.to_json, :callback => callback
          else
            render :json => @search_results.to_json, :callback => callback
          end
        }
        format.nmobile do
          array = []
          @items.each { |item|
            array << item.to_mob_json_search
          }
          render :json => array
        end
      end
    end

end
