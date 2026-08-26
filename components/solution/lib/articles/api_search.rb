# frozen_string_literal: true

class Articles::ApiSearch
  def initialize(params:, user:)
    @params = params
    @account = Account.current
    @user = user
    @search_term = params[:search_term]
  end

  def call
    return default_response if @search_term.blank?
    Solution::ArticleBlueprint.render_as_hash(searched_articles, view: api_view, root: :articles, meta: ListMetaBuilder.new(searched_articles))
  end

  private

  def default_response
    {
      articles: [],
      meta: {}
    }
  end

  def api_view
    Current.private_api? ? :private_api : :public_api
  end

  def searched_articles
    @_articles ||= Solution::Article.search(
      {
        search_term: @search_term,
        page: page,
        size: per_page,
        context: context
      },
      current_portal, @user)
  end

  def context
    @user.agent? ? 'solutions_global_search' : 'portal_solutions_global_search'
  end

  def page
    (@params[:page].to_i < 1) ? 1 : @params[:page].to_i
  end

  def per_page
    @params[:per_page].to_i.between?(1, ApiSearchConstants::MAX_ITEMS_PER_PAGE) ? @params[:per_page].to_i : ApiSearchConstants::MAX_ITEMS_PER_PAGE
  end

  def current_portal
    Portal.current || @account.main_portal_from_cache
  end
end
