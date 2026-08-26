# Article Specific searches
#
class Search::V2::SolutionsController < ApplicationController

  include Search::SearchResultJson
  include Search::V2::AbstractController
  include Itil::Permissions
  helper Search::SearchHelper

  before_action :load_ticket, only: [:related_solutions_list, :related_solutions, :search_solutions]
  # before_action :detect_multilingual_search, only: [:related_solutions, :search_solutions]

  # Find solutions for ticket
  #
  def related_solutions
    @es_search_term = @ticket.subject
    search_and_assign
    search_by_desc if @search_results.blank?

    respond_to do |format|
      format.json do
        render json: format_article_search_results(@search_results)
      end
      format.nmobile do
        mobile_results = @search_results.as_json(Mobile::Actions::Article::JSON_OPTIONS.merge(:root => false))
        render :json => mobile_results
      end
    end
  end

  def related_solutions_list
    render partial: 'search/solutions/solution_list'
  end

  def solution_article_modal
    render partial: 'search/solutions/solution_article_details_modal'
  end

  # Find solutions for insert_solution search
  # _Note_: Need to check if can be handled with related_solutions
  #
  def search_solutions
    search_and_assign

    respond_to do |format|
      format.json do
        render json: format_article_search_results(@search_results)
      end
    end
  end

  private

    def construct_es_params
      @user_groups = current_user.agent_groups.pluck(:group_id)
      super.tap do |es_params|
        es_params[:article_folder_id]   = params[:folder_id].to_i if params[:folder_id].present?
        es_params[:sort_by]             = @search_sort
        es_params[:sort_direction]      = @sort_direction
        es_params[:size]                = @size
        es_params[:from]                = @offset
        es_params.merge!(solution_article_es_params)
        es_params[:freshquery] = Solution::Language.freshquery unless es_params[:freshquery]
      end
    end

    def search_and_assign
      search(esv2_agent_models) do |results|
        @search_results = results #=> @search_results used in rendering
      end
    end

    def initialize_search_parameters
      super
      @klasses            = ['Solution::Article']
      @search_context     = :solutions_global_search
      @suggest            = true
      @no_render          = true
    end

    # @ticket used in search_solutions view
    #
    def load_ticket
      @ticket = is_native_mobile? ? current_account.tickets.find_by(display_id: params[:ticket]) : current_account.tickets.find_by(id: params[:ticket])
    end

    # ESType - [model, associations] mapping
    # Needed for loading records from DB
    #
    def esv2_agent_models
      @@esv2_agent_solution ||= {
        'article' => { model: 'Solution::Article',  associations: [ :folder ] }
      }
    end

    def search_by_desc
      if @ticket.description.blank?
        #solution articles visible to current user
        @search_results = current_user.visible_articles.where(language: Solution::Language.current_language(params[:language]))
      else
        @es_search_term = @ticket.description
        search_and_assign
      end
    end

    def format_article_search_results(search_results)
      return search_results.map do |article|
        formatted_article = article.as_json({ root: false, tailored_json: true, only: [:id, :title, :desc_un_html] })
        formatted_article['url'] = article.external? ? article.url : support_solutions_article_url(article, host: @ticket.portal_host)
        formatted_article['is_folder_visible'] = article.folder.visible?(@ticket.requester)
        formatted_article['is_published'] = article.published?
        formatted_article['is_external'] = article.external?
        formatted_article['category'] = article.folder.category.translated_name_for(language: article.language)
        formatted_article
     end
    end
end