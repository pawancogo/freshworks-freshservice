class Admin::Catalog::ItemsController < Admin::AdminController
  include AccountAdditionalSettings::AdditionalSettings
  include Helpdesk::CatalogUtility
  include Catalog::CategoryConfigHelper

  ITEMS_PER_PAGE = 30

  before_action :load_all_workspaces, :get_accessible_ws, only: [:index, :fetch_catalog_items]
  before_action :load_all_items, only: [:index]
  before_action :load_categories, only: [:index, :view_categories]
  before_action :load_category, only: [:fetch_catalog_items]
  before_action :search_or_load_all_items, only: [:fetch_catalog_items]
  before_action :validate_page_load

  def index
    respond_to do |format|
      format.html {}
      format.json {
        render :json => @all_items.to_json
      }
    end
  end

  def fetch_catalog_items
    # items listed for elastic search
    respond_to do |format|
      format.html { render partial: '/catalog/items/list_items', locals: { container: '#paginate-items', source: (params[:search_term] ? 'es' : 'main'), workspaces: @workspace_map, inPreviewMode: false, selectedLangForPreview: '' } }
      format.json { render json: {items: @all_items} }
    end
  end

  def view_categories
    respond_to do |format|
      format.html { render(partial: '/catalog/shared/view_categories') }
    end
  end

  private

  def load_all_items
    @all_items = current_account.global_catalog_items.workspace_visible
    @all_items = @all_items.where(workspace_id: @accessible_ws_array) if @accessible_ws_array.present?
    @all_items = @all_items.where(visibility: params[:item_visibility]) if params[:item_visibility].present?
    @all_items = @all_items.where(category_id: params[:category_id]) if params[:category_id].present?
    @all_items = @all_items.order(:name).paginate(page: params[:page], per_page: 30)
  end

  def search_or_load_all_items
    search_args = {visibility: params[:item_visibility]}
    if params[:search_term]
      @all_items = Catalog::Item.search_item(
        current_account,
        @category,
        params[:search_term],
        search_args,
        params[:page],
        ITEMS_PER_PAGE
      )
      # listing all items based on selected category
    else
      load_all_items
    end
  end

  def load_category
    @category = category_eval_scoper.find(params[:category_id]) if params[:category_id].present?
  end

  def category_eval_scoper
    current_account.global_catalog_categories.workspace_visible
  end

  def load_categories
    @sort_order = get_catalog_category_sort_order(current_account)
    @new_categories_count = new_categories_count
    if @sort_order == Catalog::Category::CATEGORY_SORT_ORDER[:az]
      @categories = category_eval_scoper.order(Arel.sql("catalog_categories.name COLLATE utf8mb4_general_ci"))
    else
      @categories = category_eval_scoper.order(catalog_categories_order_sql)
    end
    return unless Account.current.itsm_category_hierarchy?
    # need to see if we can parallelize these two calls as we are fetching data from redis only
    @hierarchy_max_level = catalog_hierarchy_max_level
    @category_update_in_progress = ServiceObjects::Catalog::CategoryMoveInProgressChecker.new.call
    @category_portal_customization_enabled = !!Account.current.portal_category_customization_enabled?
    @support_portal_v1 = !Account.current.support_v2?
  end

  def load_all_workspaces
    res = current_account.workspaces_from_cache.select(:display_id, :name).to_a
    @workspace_map = {}
    res.each do |workspace|
      @workspace_map[workspace.display_id] = workspace.name
    end
  end

  def validate_page_load
    render file: Rails.root.join('public', '404.html'), formats: [:html], status: :not_found, layout: false unless request.path.include?('ws/1/admin/catalog/items')
  end

  def get_accessible_ws
    accessible_ws = User.current.user_workspaces_exclude_global(:edit_service_catalog)
                        .pluck(:display_id)
                        .reject(&:zero?)
                        .presence
    @accessible_ws_array = accessible_ws ? accessible_ws.map(&:to_i) : nil
  end
end
