# frozen_string_literal: true

class Support::V2::SolutionsController < Support::V2::BaseController
  ARTICLE_LIMIT = 4
  around_replica_for(actions: %i[index show])

  # GET /support/v2/solutions?exclude=categories
  def index
    render_response(payload: articles_json.merge!(categories_json))
  end

  # GET /support/v2/solutions/:category_id?page=1&per_page=10&exclude=categories
  def show
    render_response(payload: folders_json.merge!(categories_json))
  end

  private

  def require_login
    check_portal_scope(:open_solutions)
  end

  # JSONS
  def articles_json
    { articles:  popular_articles.as_blueprint(view: :popular, root: :popular) }
  end

  def folders_json
    folders.as_blueprint(
      view: :support_home,
      root: :folders,
      limit: ARTICLE_LIMIT,
      articles_count: articles_count_map,
      meta: page_meta(folders),
      subfolders_count: subfolders_count_map
    )
  end

  def categories_json
    return {} if params[:exclude].eql?('categories')
    categories.as_blueprint(view: :support_home, root: :categories,
                            folders_count: folders_count_map)
  end
  # JSONS

  def popular_articles
    @_popular_articles ||= current_portal.popular_articles(current_user)
  end

  def category
    @_category ||= categories.find(params[:category_id])
  end

  # Loads only folders which has articles
  def folders
    @_folder ||= roots.preload(:published_articles, :root_children)
                      .visible(current_user, portal: current_portal)
                      .paginate(page_params)
  end

  def roots
    @_roots ||= category.folders.from_non_archived_workspaces.from_portal_workspaces.roots
  end

  def categories
    @_categories ||= WorkspaceStrategies::Helpers::Solution.fetch(:scoper, current_portal).accessible_solution_categories.from_non_archived_workspaces.customer_categories.from_portal_workspaces
  end

  def subfolders_count_map
    current_account.folders.where(ancestry: folders.ids.map(&:to_s)).from_portal_workspaces.group(:ancestry).except(:order).count
  end
  # Structure: {category.id => category.folders.count, ... } Example: {1=>7, 2=>3}
  def folders_count_map
    portal = current_portal if ::Account.current.multiple_portals_itsm_enabled?
    current_account.folders.visible(current_user, portal: portal).from_portal_workspaces.group('category_id').except(:order).count
  end

  # Structure: {folder.id: folder.articles.count,  ...} Example: {1=>12, 2=>2}
  def articles_count_map
    current_account.folders.joins(:published_articles).group(:id).count
  end
end
